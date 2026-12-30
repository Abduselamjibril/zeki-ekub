<?php

namespace App\Http\Controllers\Api\V1\Collector;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Collector\AssignMembersRequest;
use App\Http\Requests\Api\V1\Collector\StoreMemberRequest;
use App\Http\Requests\Api\V1\Collector\UpdateMemberRequest;
use App\Http\Resources\Api\V1\EkubMemberResource;
use App\Http\Resources\Api\V1\UserResource;
use App\Models\Ekub;
use App\Models\EkubMember;
use App\Models\User;
use App\Services\PhoneNormalizer;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;
use InvalidArgumentException;

class MemberRegistryController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $request->validate(['search' => ['nullable', 'string', 'min:2', 'max:100']]);
        $query = User::query()->where('role', 'MEMBER');
        if ($request->filled('search')) {
            $search = trim($request->string('search')->toString());
            $escaped = str_replace(['\\', '%', '_'], ['\\\\', '\\%', '\\_'], $search);
            $query->where(function ($q) use ($escaped): void {
                $q->where('full_name', 'like', "%{$escaped}%")->orWhere('phone_number', 'like', "%{$escaped}%");
            });
        }
        $members = $query->orderByDesc('is_active')->orderBy('full_name')->limit(50)->get(['id', 'full_name', 'phone_number', 'address', 'guarantor_name', 'guarantor_phone', 'is_active']);

        return response()->json(['success' => true, 'message' => 'Member search results.', 'data' => UserResource::collection($members)]);
    }

    public function show(User $member): JsonResponse
    {
        abort_unless($member->role === 'MEMBER', 404);

        return response()->json(['success' => true, 'message' => 'Member details.', 'data' => new UserResource($member)]);
    }

    public function store(StoreMemberRequest $request, PhoneNormalizer $phones): JsonResponse
    {
        $data = $request->validated();

        try {
            $phone = $phones->normalize($data['phone_number']);
            $guarantorPhone = ! empty($data['guarantor_phone']) ? $phones->normalize($data['guarantor_phone']) : null;
        } catch (InvalidArgumentException) {
            throw ValidationException::withMessages(['phone_number' => 'Enter a valid Ethiopian mobile number.']);
        }

        if (User::query()->where('phone_number', $phone)->exists()) {
            throw ValidationException::withMessages(['phone_number' => 'This phone number is already registered. Search for and assign the existing member instead.']);
        }
        if (! $data['use_default_pin'] && empty($data['pin'])) {
            throw ValidationException::withMessages(['pin' => 'Enter a 4–6 digit PIN or choose automatic PIN assignment.']);
        }

        $member = User::query()->create([
            'full_name' => $data['full_name'],
            'phone_number' => $phone,
            'pin_hash' => $data['use_default_pin'] ? '0000' : $data['pin'],
            'role' => 'MEMBER',
            'address' => $data['address'] ?? null,
            'guarantor_name' => $data['guarantor_name'] ?? null,
            'guarantor_phone' => $guarantorPhone,
            'is_active' => true,
        ]);

        return response()->json(['success' => true, 'message' => 'Member registered.', 'data' => new UserResource($member)], 201);
    }

    public function update(UpdateMemberRequest $request, User $member, PhoneNormalizer $phones): JsonResponse
    {
        abort_unless($member->role === 'MEMBER', 404);
        $data = $request->validated();

        if (array_key_exists('phone_number', $data)) {
            try {
                $phone = $phones->normalize($data['phone_number']);
            } catch (InvalidArgumentException) {
                throw ValidationException::withMessages(['phone_number' => 'Enter a valid Ethiopian mobile number.']);
            }
            if (User::query()->where('phone_number', $phone)->where('id', '!=', $member->id)->exists()) {
                throw ValidationException::withMessages(['phone_number' => 'This phone number is already registered to another user.']);
            }
            $data['phone_number'] = $phone;
        }

        if (array_key_exists('guarantor_phone', $data)) {
            try {
                $data['guarantor_phone'] = ! empty($data['guarantor_phone']) ? $phones->normalize($data['guarantor_phone']) : null;
            } catch (InvalidArgumentException) {
                throw ValidationException::withMessages(['guarantor_phone' => 'Enter a valid Ethiopian mobile number for the guarantor.']);
            }
        }

        if (! empty($data['use_default_pin'])) {
            $data['pin_hash'] = '0000';
        } elseif (! empty($data['pin'])) {
            $data['pin_hash'] = $data['pin'];
        }
        unset($data['pin'], $data['use_default_pin']);

        $member->update($data);

        if (array_key_exists('is_active', $data) && ! $data['is_active']) {
            $member->tokens()->delete();
        }

        return response()->json(['success' => true, 'message' => 'Member updated.', 'data' => new UserResource($member->fresh())]);
    }

    public function assign(AssignMembersRequest $request, Ekub $ekub): JsonResponse
    {
        abort_unless($ekub->collector_id === $request->user()->id, 404);
        if ($ekub->status !== 'DRAFT') {
            throw ValidationException::withMessages(['ekub' => 'Members can only be assigned while the Ekub is in draft.']);
        }
        $data = $request->validated();
        $members = User::query()->whereIn('id', $data['user_ids'])->where('role', 'MEMBER')->get();
        if ($members->count() !== count($data['user_ids'])) {
            throw ValidationException::withMessages(['user_ids' => 'Every selected account must be a registered member.']);
        }

        return DB::transaction(function () use ($ekub, $members): JsonResponse {
            $currentCount = $ekub->members()->count();
            if ($ekub->type === 'INDIVIDUAL_DAILY_CREDIT' && $currentCount + $members->whereNotIn('id', $ekub->members()->pluck('user_id'))->count() > 1) {
                throw ValidationException::withMessages(['user_ids' => 'An individual savings and credit Ekub can have only one member.']);
            }
            foreach ($members as $member) {
                EkubMember::query()->firstOrCreate(['ekub_id' => $ekub->id, 'user_id' => $member->id]);
            }

            return response()->json([
                'success' => true,
                'message' => 'Members assigned.',
                'data' => EkubMemberResource::collection($ekub->members()->with('user:id,full_name,phone_number')->get()),
            ]);
        });
    }
}
