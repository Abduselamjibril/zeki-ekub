<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Claim\DecideClaimRequest;
use App\Http\Requests\Api\V1\Claim\RespondClaimRequest;
use App\Http\Requests\Api\V1\Claim\StoreClaimRequest;
use App\Http\Resources\Api\V1\ClaimRequestResource;
use App\Models\ClaimRequest;
use App\Models\Ekub;
use App\Models\EkubMember;
use App\Services\ClaimRequestService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class ClaimRequestController extends Controller
{
    public function memberIndex(Request $request): JsonResponse
    {
        $user = $request->user();
        $ekubIds = $user->memberships()->pluck('ekub_id');

        $myRequests = ClaimRequest::query()
            ->whereHas('member', fn ($q) => $q->where('user_id', $user->id))
            ->with(['ekub:id,name,type', 'responses.user:id,full_name'])
            ->latest()
            ->get();

        $openProposals = ClaimRequest::query()
            ->whereIn('ekub_id', $ekubIds)
            ->where('request_type', 'SPECIFIC_ROUND')
            ->where('status', 'PENDING_COLLECTOR_DECISION')
            ->whereHas('member', fn ($q) => $q->where('user_id', '!=', $user->id))
            ->with(['ekub:id,name,type', 'member.user:id,full_name', 'responses.user:id,full_name'])
            ->latest()
            ->get();

        return response()->json([
            'success' => true,
            'message' => 'Member claim requests and open proposals.',
            'data' => [
                'my_requests' => ClaimRequestResource::collection($myRequests),
                'open_proposals' => ClaimRequestResource::collection($openProposals),
            ],
        ]);
    }

    public function options(Request $request, Ekub $ekub, ClaimRequestService $claims): JsonResponse
    {
        return response()->json(['success' => true, 'message' => 'Claim request options.', 'data' => $claims->deferOptions($ekub, $request->user())]);
    }

    public function store(StoreClaimRequest $request, Ekub $ekub, ClaimRequestService $claims): JsonResponse
    {
        $data = $request->validated();
        $membership = EkubMember::query()->where('ekub_id', $ekub->id)->where('user_id', $request->user()->id)->firstOrFail();
        $claimRequest = $claims->create($membership, $request->user(), $data['request_type'], $data['requested_round'] ?? null, $data['note'] ?? null);

        return response()->json(['success' => true, 'message' => 'Claim arrangement request submitted to the collector.', 'data' => new ClaimRequestResource($claimRequest)], 201);
    }

    public function respond(RespondClaimRequest $request, ClaimRequest $claimRequest, ClaimRequestService $claims): JsonResponse
    {
        $data = $request->validated();
        $claims->respond($claimRequest, $request->user(), $data['response'], $data['comment'] ?? null);

        return response()->json(['success' => true, 'message' => 'Your response was recorded.', 'data' => null]);
    }

    public function index(Request $request): JsonResponse
    {
        $query = ClaimRequest::query()->whereHas('ekub', fn ($q) => $q->where('collector_id', $request->user()->id))
            ->with(['ekub:id,name,type', 'member.user:id,full_name,phone_number', 'responses.user:id,full_name'])
            ->latest();
        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }

        $claims = $query->paginate(30);
        $claims->through(fn (ClaimRequest $c) => new ClaimRequestResource($c));

        return response()->json(['success' => true, 'message' => 'Claim requests.', 'data' => $claims]);
    }

    public function decide(DecideClaimRequest $request, ClaimRequest $claimRequest, ClaimRequestService $claims): JsonResponse
    {
        $data = $request->validated();
        $result = $claims->decide($claimRequest, $request->user(), $data['decision'], $data['reason'] ?? null, $data['resolution_method'] ?? null);

        return response()->json(['success' => true, 'message' => 'Claim request decision recorded.', 'data' => new ClaimRequestResource($result)]);
    }

    public function runDisputedDraw(Request $request, ClaimRequest $claimRequest, ClaimRequestService $claims): JsonResponse
    {
        $data = $request->validate([
            'draw_method' => ['required', Rule::in(['AUTOMATIC', 'MANUAL'])],
            'override_unpaid' => ['sometimes', 'boolean'],
            'winner_user_id' => ['nullable', 'integer', 'exists:users,id', 'required_if:draw_method,MANUAL'],
            'notes' => ['nullable', 'string', 'max:2000'],
        ]);
        $result = $claims->runDisputedDraw(
            $claimRequest, $request->user(), $data['draw_method'], $data['override_unpaid'] ?? false,
            $data['winner_user_id'] ?? null, $data['notes'] ?? null,
        );

        return response()->json(['success' => true, 'message' => 'Disputed claim draw completed.', 'data' => new ClaimRequestResource($result)]);
    }
}
