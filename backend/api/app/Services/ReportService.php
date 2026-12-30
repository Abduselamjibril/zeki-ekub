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
        $ekubStats = Ekub::query()
            ->where('collector_id', $collector->id)
            ->selectRaw('COUNT(*) as total_count')
            ->selectRaw("SUM(CASE WHEN status = 'ACTIVE' THEN 1 ELSE 0 END) as active_count")
            ->selectRaw("SUM(CASE WHEN status = 'COMPLETED' THEN 1 ELSE 0 END) as completed_count")
            ->first();

        $totalEkubs = (int) ($ekubStats->total_count ?? 0);
        if ($totalEkubs === 0) {
            return [
                'ekub_count' => 0,
                'active_ekubs' => 0,
                'completed_ekubs' => 0,
                'expected_amount' => '0.00',
                'collected_amount' => '0.00',
                'earned_commission' => '0.00',
                'pending_payment_reviews' => 0,
                'pending_claim_requests' => 0,
                'pending_credit_requests' => 0,
                'overdue_instalments' => 0,
                'payouts_awaiting_confirmation' => 0,
                'disputed_payouts' => 0,
            ];
        }

        $idsQuery = Ekub::query()->where('collector_id', $collector->id)->select('id');

        $instalmentStats = Instalment::query()
            ->whereIn('ekub_id', $idsQuery)
            ->selectRaw('COALESCE(SUM(total_amount), 0) as expected_amount')
            ->selectRaw("COALESCE(SUM(CASE WHEN status = 'PAID' THEN total_amount ELSE 0 END), 0) as collected_amount")
            ->selectRaw("COALESCE(SUM(CASE WHEN status = 'PAID' THEN commission_amount ELSE 0 END), 0) as earned_commission")
            ->selectRaw("SUM(CASE WHEN status = 'OVERDUE' THEN 1 ELSE 0 END) as overdue_count")
            ->first();

        $payoutStats = $this->payoutQuery($collector)
            ->selectRaw("SUM(CASE WHEN status = 'AWAITING_RECIPIENT_CONFIRMATION' THEN 1 ELSE 0 END) as awaiting_count")
            ->selectRaw("SUM(CASE WHEN status = 'DISPUTED' THEN 1 ELSE 0 END) as disputed_count")
            ->first();

        return [
            'ekub_count' => $totalEkubs,
            'active_ekubs' => (int) ($ekubStats->active_count ?? 0),
            'completed_ekubs' => (int) ($ekubStats->completed_count ?? 0),
            'expected_amount' => (string) ($instalmentStats->expected_amount ?? '0.00'),
            'collected_amount' => (string) ($instalmentStats->collected_amount ?? '0.00'),
            'earned_commission' => (string) ($instalmentStats->earned_commission ?? '0.00'),
            'pending_payment_reviews' => PaymentSubmission::query()->where('status', 'PENDING')->whereHas('instalment', fn ($q) => $q->whereIn('ekub_id', $idsQuery))->count(),
            'pending_claim_requests' => ClaimRequest::query()->whereIn('ekub_id', $idsQuery)->whereIn('status', ['PENDING_COLLECTOR_DECISION', 'DRAW_REQUIRED'])->count(),
            'pending_credit_requests' => CreditRequest::query()->whereIn('ekub_id', $idsQuery)->whereIn('status', ['PENDING_COLLECTOR_DECISION', 'PENDING_MEMBER_APPROVAL'])->count(),
            'overdue_instalments' => (int) ($instalmentStats->overdue_count ?? 0),
            'payouts_awaiting_confirmation' => (int) ($payoutStats->awaiting_count ?? 0),
            'disputed_payouts' => (int) ($payoutStats->disputed_count ?? 0),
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
        $unpaidStatuses = ['UNPAID', 'OVERDUE', 'PENDING_VERIFICATION'];

        return EkubMember::query()->where('credit_status', 'DISBURSED')
            ->whereHas('ekub', fn ($query) => $query->where('collector_id', $collector->id))
            ->with(['ekub:id,name,total_rounds', 'user:id,full_name,phone_number'])
            ->withCount(['instalments as remaining_instalments_count' => fn ($q) => $q->whereIn('status', $unpaidStatuses)])
            ->withSum(['instalments as remaining_repayment_sum' => fn ($q) => $q->whereIn('status', $unpaidStatuses)], 'total_amount')
            ->get()->map(fn ($membership) => [
                'member' => $membership->user,
                'ekub' => $membership->ekub,
                'credit_amount' => (string) $membership->credit_amount,
                'remaining_instalments' => (int) ($membership->remaining_instalments_count ?? 0),
                'remaining_repayment_amount' => (string) ($membership->remaining_repayment_sum ?? '0.00'),
            ])->all();
    }

    public function memberDashboard(User $member): array
    {
        $priority = ['ACTIVE' => 0, 'COMPLETED' => 1, 'DRAFT' => 2, 'INACTIVE' => 3];

        $memberships = $member->memberships()->with([
            'ekub.payouts',
            'instalments' => fn ($query) => $query->orderBy('round_number'),
            'payouts' => fn ($query) => $query->with('events.actor:id,full_name')->latest(),
        ])->get()->sortBy(fn ($m) => [$priority[$m->ekub?->status ?? ''] ?? 4, -($m->ekub_id)])->values();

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
