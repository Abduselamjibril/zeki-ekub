<?php

namespace App\Services;

use App\Http\Resources\Api\V1\ClaimRequestResource;
use App\Http\Resources\Api\V1\CreditRequestResource;
use App\Http\Resources\Api\V1\DrawResource;
use App\Http\Resources\Api\V1\EkubResource;
use App\Http\Resources\Api\V1\InstalmentResource;
use App\Http\Resources\Api\V1\PaymentSubmissionResource;
use App\Http\Resources\Api\V1\PayoutResource;
use App\Models\ClaimRequest;
use App\Models\CreditRequest;
use App\Models\Draw;
use App\Models\Ekub;
use App\Models\EkubMember;
use App\Models\Instalment;
use App\Models\PaymentSubmission;
use App\Models\Payout;
use App\Models\User;

class ReportService
{
    public function collectorDashboard(User $collector): array
    {
        $ekubs = Ekub::query()->where('collector_id', $collector->id)->withCount('members')->get();
        $ids = $ekubs->modelKeys();

        return [
            'ekub_count' => $ekubs->count(),
            'active_ekubs' => $ekubs->where('status', 'ACTIVE')->count(),
            'completed_ekubs' => $ekubs->where('status', 'COMPLETED')->count(),
            'expected_amount' => (string) ($ids ? Instalment::query()->whereIn('ekub_id', $ids)->sum('total_amount') : '0.00'),
            'collected_amount' => (string) ($ids ? Instalment::query()->whereIn('ekub_id', $ids)->where('status', 'PAID')->sum('total_amount') : '0.00'),
            'earned_commission' => (string) ($ids ? Instalment::query()->whereIn('ekub_id', $ids)->where('status', 'PAID')->sum('commission_amount') : '0.00'),
            'pending_payment_reviews' => $ids ? PaymentSubmission::query()->where('status', 'PENDING')->whereHas('instalment', fn ($q) => $q->whereIn('ekub_id', $ids))->count() : 0,
            'pending_claim_requests' => $ids ? ClaimRequest::query()->whereIn('ekub_id', $ids)->whereIn('status', ['PENDING_COLLECTOR_DECISION', 'DRAW_REQUIRED'])->count() : 0,
            'pending_credit_requests' => $ids ? CreditRequest::query()->whereIn('ekub_id', $ids)->whereIn('status', ['PENDING_COLLECTOR_DECISION', 'PENDING_MEMBER_APPROVAL'])->count() : 0,
            'overdue_instalments' => $ids ? Instalment::query()->whereIn('ekub_id', $ids)->where('status', 'OVERDUE')->count() : 0,
            'payouts_awaiting_confirmation' => $this->payoutQuery($collector)->where('status', 'AWAITING_RECIPIENT_CONFIRMATION')->count(),
            'disputed_payouts' => $this->payoutQuery($collector)->where('status', 'DISPUTED')->count(),
        ];
    }

    public function paymentMatrix(Ekub $ekub, int $round): array
    {
        return $ekub->members()->with(['user:id,full_name,phone_number', 'instalments' => fn ($q) => $q->where('round_number', $round)])
            ->get()->map(fn ($membership) => [
                'member' => $membership->user,
                'instalment' => $membership->instalments->first() ? new InstalmentResource($membership->instalments->first()) : null,
                'status' => $membership->instalments->first()?->status ?? 'NOT_GENERATED',
            ])->all();
    }

    public function collectorPayouts(User $collector, ?string $status = null)
    {
        $query = $this->payoutQuery($collector)->with(['recipient:id,full_name,phone_number', 'ekub:id,name,type', 'events.actor:id,full_name'])->latest();
        if ($status) {
            $query->where('status', $status);
        }
        $payouts = $query->paginate(30);
        $payouts->through(fn (Payout $p) => new PayoutResource($p));

        return $payouts;
    }

    public function collectorDrawHistory(Ekub $ekub)
    {
        $draws = Draw::query()->where('ekub_id', $ekub->id)
            ->with(['winner:id,full_name,phone_number', 'payout'])
            ->orderBy('round_number')->get();

        return DrawResource::collection($draws);
    }

    public function reservedPositions(Ekub $ekub)
    {
        $claims = ClaimRequest::query()
            ->where('ekub_id', $ekub->id)
            ->where('request_type', 'DEFER_LAST')
            ->where('status', 'APPROVED')
            ->with(['member.user:id,full_name,phone_number'])
            ->orderBy('reservation_order')
            ->get();

        return ClaimRequestResource::collection($claims);
    }

    public function exceptionDecisions(Ekub $ekub)
    {
        $claims = ClaimRequest::query()
            ->where('ekub_id', $ekub->id)
            ->whereIn('status', ['APPROVED', 'REJECTED', 'AGREED', 'DRAW_REQUIRED', 'DRAW_COMPLETE'])
            ->with(['member.user:id,full_name,phone_number', 'responses.user:id,full_name'])
            ->latest('decided_at')
            ->get();

        return ClaimRequestResource::collection($claims);
    }

    public function overdueInstalments(User $collector)
    {
        return Instalment::query()->where('status', 'OVERDUE')
            ->whereHas('ekub', fn ($query) => $query->where('collector_id', $collector->id))
            ->with(['ekub:id,name', 'user:id,full_name,phone_number'])
            ->orderBy('due_date')->paginate(50);
    }

    public function creditLedger(User $collector): array
    {
        return EkubMember::query()->where('credit_status', 'DISBURSED')
            ->whereHas('ekub', fn ($query) => $query->where('collector_id', $collector->id))
            ->with(['ekub:id,name,total_rounds', 'user:id,full_name,phone_number'])
            ->get()->map(fn ($membership) => [
                'member' => $membership->user,
                'ekub' => $membership->ekub,
                'credit_amount' => (string) $membership->credit_amount,
                'remaining_instalments' => $membership->instalments()->whereIn('status', ['UNPAID', 'OVERDUE', 'PENDING_VERIFICATION'])->count(),
                'remaining_repayment_amount' => (string) $membership->instalments()->whereIn('status', ['UNPAID', 'OVERDUE', 'PENDING_VERIFICATION'])->sum('total_amount'),
            ])->all();
    }

    public function memberDashboard(User $member): array
    {
        $memberships = $member->memberships()->with([
            'ekub.payouts',
            'instalments' => fn ($query) => $query->orderBy('round_number'),
            'payouts' => fn ($query) => $query->with('events.actor:id,full_name')->latest(),
        ])->get();

        return $memberships->map(fn ($membership) => $this->formatMemberEkub($membership, $member))->all();
    }

    public function memberEkubDetail(Ekub $ekub, User $member): array
    {
        $membership = $member->memberships()
            ->where('ekub_id', $ekub->id)
            ->with([
                'ekub.payouts',
                'instalments' => fn ($query) => $query->orderBy('round_number'),
                'payouts' => fn ($query) => $query->with('events.actor:id,full_name')->latest(),
            ])
            ->firstOrFail();

        return $this->formatMemberEkub($membership, $member);
    }

    private function formatMemberEkub(EkubMember $membership, User $member): array
    {
        $groupWinners = Draw::query()
            ->where('ekub_id', $membership->ekub_id)
            ->with('winner:id,full_name,phone_number')
            ->orderBy('round_number')
            ->get();

        $myClaimRequests = ClaimRequest::query()
            ->where('ekub_member_id', $membership->id)
            ->with(['responses.user:id,full_name'])
            ->latest()
            ->get();

        $openProposals = ClaimRequest::query()
            ->where('ekub_id', $membership->ekub_id)
            ->where('request_type', 'SPECIFIC_ROUND')
            ->where('status', 'PENDING_COLLECTOR_DECISION')
            ->where('ekub_member_id', '!=', $membership->id)
            ->with(['member.user:id,full_name', 'responses.user:id,full_name'])
            ->latest()
            ->get();

        $creditRequests = CreditRequest::query()
            ->where('ekub_member_id', $membership->id)
            ->latest()
            ->get();

        $paymentSubmissions = PaymentSubmission::query()
            ->where('user_id', $member->id)
            ->whereHas('instalment', fn ($q) => $q->where('ekub_id', $membership->ekub_id))
            ->with('instalment:id,round_number,due_date,total_amount')
            ->latest()
            ->get();

        $nextDue = $membership->instalments->first(fn ($item) => in_array($item->status, ['UNPAID', 'OVERDUE', 'REJECTED'], true));

        return [
            'membership_id' => $membership->id,
            'ekub' => new EkubResource($membership->ekub),
            'claim_state' => $membership->claim_state,
            'credit_status' => $membership->credit_status,
            'instalments' => InstalmentResource::collection($membership->instalments),
            'next_due' => $nextDue ? new InstalmentResource($nextDue) : null,
            'payouts' => PayoutResource::collection($membership->payouts),
            'past_claims' => DrawResource::collection($groupWinners->where('winner_user_id', $member->id)->values()),
            'group_winners' => DrawResource::collection($groupWinners),
            'my_claim_requests' => ClaimRequestResource::collection($myClaimRequests),
            'open_claim_proposals' => ClaimRequestResource::collection($openProposals),
            'credit_requests' => CreditRequestResource::collection($creditRequests),
            'payment_submissions' => PaymentSubmissionResource::collection($paymentSubmissions),
        ];
    }

    private function payoutQuery(User $collector)
    {
        return Payout::query()->whereHas('ekub', fn ($query) => $query->where('collector_id', $collector->id));
    }
}
