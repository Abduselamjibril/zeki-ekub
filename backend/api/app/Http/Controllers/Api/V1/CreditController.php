<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\CreditRequestResource;
use App\Models\CreditRequest;
use App\Models\Ekub;
use App\Models\User;
use App\Services\IndividualCreditService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class CreditController extends Controller
{
    public function memberIndex(Request $request): JsonResponse
    {
        $requests = CreditRequest::query()
            ->whereHas('member', fn ($q) => $q->where('user_id', $request->user()->id))
            ->with(['ekub:id,name,type'])
            ->latest()
            ->paginate(30);
        $requests->through(fn (CreditRequest $cr) => new CreditRequestResource($cr));

        return response()->json(['success' => true, 'message' => 'Member credit requests.', 'data' => $requests]);
    }

    public function memberRequest(Request $request, Ekub $ekub, IndividualCreditService $credits): JsonResponse
    {
        $data = $request->validate(['note' => ['nullable', 'string', 'max:2000']]);
        $result = $credits->memberRequest($ekub, $request->user(), $data['note'] ?? null);
        return response()->json(['success' => true, 'message' => 'Credit request submitted to the collector.', 'data' => new CreditRequestResource($result)], 201);
    }

    public function collectorRequest(Request $request, Ekub $ekub, IndividualCreditService $credits): JsonResponse
    {
        $data = $request->validate([
            'member_user_id' => ['required', 'integer', 'exists:users,id'],
            'note' => ['nullable', 'string', 'max:2000'],
        ]);
        $member = User::query()->findOrFail($data['member_user_id']);
        $result = $credits->collectorRequest($ekub, $request->user(), $member, $data['note'] ?? null);
        return response()->json(['success' => true, 'message' => 'Credit request entered; member approval is pending.', 'data' => new CreditRequestResource($result)], 201);
    }

    public function memberApprove(Request $request, CreditRequest $creditRequest, IndividualCreditService $credits): JsonResponse
    {
        $result = $credits->memberApprove($creditRequest, $request->user());
        return response()->json(['success' => true, 'message' => 'Credit request approved by member; collector decision is pending.', 'data' => new CreditRequestResource($result)]);
    }

    public function index(Request $request): JsonResponse
    {
        $query = CreditRequest::query()->whereHas('ekub', fn ($q) => $q->where('collector_id', $request->user()->id))
            ->with(['ekub:id,name,type', 'member.user:id,full_name,phone_number'])->latest();
        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }
        $requests = $query->paginate(30);
        $requests->through(fn (CreditRequest $cr) => new CreditRequestResource($cr));

        return response()->json(['success' => true, 'message' => 'Credit requests.', 'data' => $requests]);
    }

    public function decide(Request $request, CreditRequest $creditRequest, IndividualCreditService $credits): JsonResponse
    {
        $data = $request->validate([
            'decision' => ['required', Rule::in(['APPROVE', 'REJECT'])],
            'reason' => ['nullable', 'string', 'min:3', 'max:2000', 'required_if:decision,REJECT'],
        ]);
        $result = $credits->decide($creditRequest, $request->user(), $data['decision'], $data['reason'] ?? null);
        return response()->json(['success' => true, 'message' => 'Credit decision recorded.', 'data' => new CreditRequestResource($result)]);
    }
}
