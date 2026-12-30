<?php

namespace App\Http\Controllers\Api\V1\Collector;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Collector\StoreEkubRequest;
use App\Http\Requests\Api\V1\Collector\UpdateEkubRequest;
use App\Http\Resources\Api\V1\EkubResource;
use App\Models\Ekub;
use App\Services\EkubScheduleService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;

class EkubController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $ekubs = Ekub::query()->where('collector_id', $request->user()->id)
            ->withCount('members')->with('payouts')
            ->orderByRaw("CASE status WHEN 'ACTIVE' THEN 0 WHEN 'DRAFT' THEN 1 WHEN 'COMPLETED' THEN 2 WHEN 'INACTIVE' THEN 3 ELSE 4 END")
            ->latest()
            ->paginate(20);
        $ekubs->through(fn (Ekub $ekub) => new EkubResource($ekub));

        return response()->json(['success' => true, 'message' => 'Ekubs.', 'data' => $ekubs]);
    }

    public function show(Request $request, Ekub $ekub): JsonResponse
    {
        abort_unless($ekub->collector_id === $request->user()->id, 404);
        $ekub->loadCount('members')->load([
            'members.user',
            'members.instalments' => fn ($q) => $q->orderBy('round_number'),
            'payouts',
        ]);

        return response()->json(['success' => true, 'message' => 'Ekub details.', 'data' => new EkubResource($ekub)]);
    }

    public function store(StoreEkubRequest $request): JsonResponse
    {
        $data = $request->validated();
        if ($data['frequency'] === 'CUSTOM' && empty($data['custom_interval_days'])) {
            return response()->json(['success' => false, 'message' => 'Custom frequency needs an interval in days.', 'data' => null], 422);
        }

        $ekub = Ekub::query()->create([
            ...$data,
            'collector_id' => $request->user()->id,
            'automatic_draw_enabled' => $data['automatic_draw_enabled'] ?? false,
            'status' => 'DRAFT',
        ]);

        return response()->json(['success' => true, 'message' => 'Ekub created as draft.', 'data' => new EkubResource($ekub)], 201);
    }

    public function update(UpdateEkubRequest $request, Ekub $ekub): JsonResponse
    {
        abort_unless($ekub->collector_id === $request->user()->id, 404);
        $data = $request->validated();

        if ($ekub->status === 'DRAFT') {
            $frequency = $data['frequency'] ?? $ekub->frequency;
            $customDays = $data['custom_interval_days'] ?? $ekub->custom_interval_days;
            if ($frequency === 'CUSTOM' && empty($customDays)) {
                return response()->json(['success' => false, 'message' => 'Custom frequency needs an interval in days.', 'data' => null], 422);
            }

            $ekub->update($data);

            return response()->json(['success' => true, 'message' => 'Draft Ekub updated.', 'data' => new EkubResource($ekub->fresh())]);
        }

        if ($ekub->status !== 'ACTIVE') {
            throw ValidationException::withMessages(['status' => 'Only draft or active Ekubs can be updated.']);
        }

        $lockedFields = ['type', 'base_amount', 'commission_type', 'commission_value', 'frequency', 'custom_interval_days', 'total_rounds', 'start_date', 'draw_schedule'];
        foreach ($lockedFields as $field) {
            if (array_key_exists($field, $data)) {
                throw ValidationException::withMessages([$field => 'Financial and schedule fields cannot be changed after activation.']);
            }
        }

        $allowed = array_intersect_key($data, array_flip(['name', 'automatic_draw_enabled', 'draw_reminder_lead_minutes']));
        $ekub->update($allowed);

        return response()->json(['success' => true, 'message' => 'Ekub settings updated.', 'data' => new EkubResource($ekub->fresh())]);
    }

    public function deactivate(Request $request, Ekub $ekub): JsonResponse
    {
        abort_unless($ekub->collector_id === $request->user()->id, 404);
        if (! in_array($ekub->status, ['ACTIVE', 'COMPLETED'], true)) {
            throw ValidationException::withMessages(['status' => 'Only active or completed Ekubs can be deactivated.']);
        }

        $ekub->update(['status' => 'INACTIVE']);

        return response()->json(['success' => true, 'message' => 'Ekub deactivated.', 'data' => new EkubResource($ekub->fresh())]);
    }

    public function reactivate(Request $request, Ekub $ekub): JsonResponse
    {
        abort_unless($ekub->collector_id === $request->user()->id, 404);
        if ($ekub->status !== 'INACTIVE') {
            throw ValidationException::withMessages(['status' => 'Only inactive Ekubs can be reactivated.']);
        }

        $ekub->update(['status' => 'ACTIVE']);

        return response()->json(['success' => true, 'message' => 'Ekub reactivated.', 'data' => new EkubResource($ekub->fresh())]);
    }

    public function destroy(Request $request, Ekub $ekub): JsonResponse
    {
        abort_unless($ekub->collector_id === $request->user()->id, 404);
        if ($ekub->status !== 'DRAFT') {
            throw ValidationException::withMessages(['status' => 'Only draft Ekubs can be deleted.']);
        }

        $ekub->delete();

        return response()->json(['success' => true, 'message' => 'Draft Ekub deleted.', 'data' => null]);
    }

    public function activate(Request $request, Ekub $ekub, EkubScheduleService $schedules): JsonResponse
    {
        abort_unless($ekub->collector_id === $request->user()->id, 404);
        $schedules->activate($ekub);

        return response()->json(['success' => true, 'message' => 'Ekub activated and instalments generated.', 'data' => new EkubResource($ekub->fresh())]);
    }
}
