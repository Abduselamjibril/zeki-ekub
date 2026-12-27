<?php

namespace App\Services;

use App\Models\CreditRequest;
use App\Models\Ekub;
use App\Models\EkubMember;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class IndividualCreditService
{
    public function memberRequest(Ekub $ekub, User $member, ?string $note = null): CreditRequest
    {
        $membership = $this->membership($ekub, $member);
        $this->ensureCanRequest($ekub, $membership);
        $request = CreditRequest::query()->create([
            'ekub_id' => $ekub->id, 'ekub_member_id' => $membership->id,
            'origin' => 'MEMBER_APP', 'member_approval_status' => 'APPROVED',
            'member_approved_at' => now(), 'status' => 'PENDING_COLLECTOR_DECISION',
            'member_note' => $note,
        ]);
        app(NotificationService::class)->send($ekub->collector, 'Credit request needs review', 'A member requested an early credit advance in the app.', 'CREDIT_REQUEST', $request->id);
        return $request;
    }

    public function collectorRequest(Ekub $ekub, User $collector, User $member, ?string $note = null): CreditRequest
    {
        $this->assertCollector($ekub, $collector);
        $membership = $this->membership($ekub, $member);
        $this->ensureCanRequest($ekub, $membership);
        $request = CreditRequest::query()->create([
            'ekub_id' => $ekub->id, 'ekub_member_id' => $membership->id,
            'origin' => 'COLLECTOR_IN_PERSON', 'member_approval_status' => 'PENDING',
            'status' => 'PENDING_MEMBER_APPROVAL', 'member_note' => $note,
        ]);
        app(NotificationService::class)->send($member, 'Confirm credit request', 'The collector recorded your in-person or phone request. Approve it in the app to create the shared record.', 'CREDIT_MEMBER_APPROVAL', $request->id);
        return $request;
    }

    public function memberApprove(CreditRequest $creditRequest, User $member): CreditRequest
    {
        return DB::transaction(function () use ($creditRequest, $member): CreditRequest {
            $request = CreditRequest::query()->with('member')->lockForUpdate()->findOrFail($creditRequest->id);
            if ($request->member->user_id !== $member->id || $request->status !== 'PENDING_MEMBER_APPROVAL') {
                throw ValidationException::withMessages(['credit_request' => 'This request is not waiting for your approval.']);
            }
            $request->update(['member_approval_status' => 'APPROVED', 'member_approved_at' => now(), 'status' => 'PENDING_COLLECTOR_DECISION']);
            app(NotificationService::class)->send($request->ekub->collector, 'Member approved credit request', 'The member approved the collector-entered credit request.', 'CREDIT_REQUEST', $request->id);
            return $request->refresh();
        });
    }

    public function decide(CreditRequest $creditRequest, User $collector, string $decision, ?string $reason = null): CreditRequest
    {
        return DB::transaction(function () use ($creditRequest, $collector, $decision, $reason): CreditRequest {
            $request = CreditRequest::query()->with('ekub.collector', 'member.user')->lockForUpdate()->findOrFail($creditRequest->id);
            $this->assertCollector($request->ekub, $collector);
            if ($request->status !== 'PENDING_COLLECTOR_DECISION') {
                throw ValidationException::withMessages(['credit_request' => 'This request is not ready for a collector decision.']);
            }
            if ($decision === 'REJECT' && trim((string) $reason) === '') {
                throw ValidationException::withMessages(['reason' => 'A rejection reason is required.']);
            }
            if (! in_array($decision, ['APPROVE', 'REJECT'], true)) {
                throw ValidationException::withMessages(['decision' => 'Choose approve or reject.']);
            }
            $status = $decision === 'APPROVE' ? 'APPROVED' : 'REJECTED';
            $request->update(['status' => $status, 'decision_reason' => $reason, 'decided_by' => $collector->id, 'decided_at' => now()]);
            app(NotificationService::class)->send(
                $request->member->user,
                $decision === 'APPROVE' ? 'Credit request approved' : 'Credit request rejected',
                $decision === 'APPROVE' ? 'Your early credit request was approved. The collector will record the payout after disbursement.' : "Your credit request was rejected: {$reason}",
                'CREDIT_DECISION', $request->id,
            );
            return $request->refresh();
        });
    }

    private function membership(Ekub $ekub, User $member): EkubMember
    {
        if ($ekub->type !== 'INDIVIDUAL_DAILY_CREDIT' || $member->role !== 'MEMBER') {
            throw ValidationException::withMessages(['ekub' => 'This action is only available for an individual savings and credit Ekub.']);
        }
        return EkubMember::query()->where('ekub_id', $ekub->id)->where('user_id', $member->id)->firstOrFail();
    }

    private function ensureCanRequest(Ekub $ekub, EkubMember $member): void
    {
        if ($member->credit_status !== 'NONE' || $ekub->status !== 'ACTIVE'
            || ! $member->instalments()->where('status', '!=', 'PAID')->exists()) {
            throw ValidationException::withMessages(['credit_request' => 'An early credit request is not available for this plan state.']);
        }
        if (CreditRequest::query()->where('ekub_member_id', $member->id)->whereIn('status', ['PENDING_MEMBER_APPROVAL', 'PENDING_COLLECTOR_DECISION', 'APPROVED', 'DISBURSED'])->exists()) {
            throw ValidationException::withMessages(['credit_request' => 'An early credit request already exists for this plan.']);
        }
    }

    private function assertCollector(Ekub $ekub, User $collector): void
    {
        if (! $collector->isCollector() || $ekub->collector_id !== $collector->id) {
            throw ValidationException::withMessages(['collector' => 'You cannot manage credit requests for this Ekub.']);
        }
    }
}
