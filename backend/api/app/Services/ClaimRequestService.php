<?php

namespace App\Services;

use App\Models\ClaimRequest;
use App\Models\Ekub;
use App\Models\EkubMember;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class ClaimRequestService
{
    public function create(EkubMember $member, User $requester, string $type, ?int $round, ?string $note = null): ClaimRequest
    {
        if ($requester->role !== 'MEMBER' || $member->user_id !== $requester->id || $member->ekub->type !== 'GROUP_ROTATING') {
            throw ValidationException::withMessages(['ekub' => 'Claim requests are available only to members of group rotating Ekubs.']);
        }
        if ($member->claim_state !== 'NOT_CLAIMED') {
            throw ValidationException::withMessages(['claim' => 'A member who already received a claim cannot request another.']);
        }
        if ($type === 'SPECIFIC_ROUND' && (! $round || $round < 1 || $round > $member->ekub->total_rounds)) {
            throw ValidationException::withMessages(['requested_round' => 'Choose a valid round for the request.']);
        }
        if ($type === 'SKIP_ROUND' && (! $round || $round < 1 || $round > $member->ekub->total_rounds)) {
            throw ValidationException::withMessages(['requested_round' => 'Choose the draw round to skip.']);
        }

        $request = ClaimRequest::query()->create([
            'ekub_id' => $member->ekub_id,
            'ekub_member_id' => $member->id,
            'request_type' => $type,
            'requested_round' => $round,
            'member_note' => $note,
            'status' => 'PENDING_COLLECTOR_DECISION',
        ]);

        $notifications = app(NotificationService::class);
        $notifications->send($member->ekub->collector, 'Claim request needs review', "A member submitted a {$type} claim request.", 'CLAIM_REQUEST', $request->id);
        if ($type === 'SPECIFIC_ROUND') {
            $others = $member->ekub->members()->with('user')->where('user_id', '!=', $requester->id)->get()->pluck('user');
            $notifications->sendToMany($others, 'Specific-round proposal', "A member proposed a claim for round {$round}. Register interest or disagreement in the app.", 'CLAIM_PROPOSAL', $request->id);
        }

        return $request;
    }

    public function deferOptions(Ekub $ekub, User $member): array
    {
        if ($ekub->type !== 'GROUP_ROTATING' || ! $ekub->members()->where('user_id', $member->id)->exists()) {
            throw ValidationException::withMessages(['ekub' => 'This member is not enrolled in a group Ekub.']);
        }
        $assigned = $ekub->draws()->pluck('round_number')->map(fn ($round) => (int) $round)->all();
        $reserved = $ekub->claimRequests()
            ->where('request_type', 'DEFER_LAST')
            ->where('status', 'APPROVED')
            ->whereNotNull('resolved_round')
            ->pluck('resolved_round')
            ->map(fn ($round) => (int) $round)
            ->all();
        $occupied = array_unique([...$assigned, ...$reserved]);

        $availableRound = null;
        for ($round = $ekub->total_rounds; $round >= 1; $round--) {
            if (! in_array($round, $occupied, true)) { $availableRound = $round; break; }
        }

        return [
            'next_available_round' => $availableRound,
            'last_round_available' => ! in_array($ekub->total_rounds, $assigned, true),
            'message' => $availableRound === $ekub->total_rounds
                ? 'The final round is currently available, but the collector must approve the request.'
                : ($availableRound ? "The final round is already assigned. The next available late position is round {$availableRound}; the collector must approve the request." : 'No rounds remain unassigned.'),
        ];
    }

    public function respond(ClaimRequest $request, User $member, string $response, ?string $comment = null): void
    {
        if ($request->request_type !== 'SPECIFIC_ROUND' || $request->status !== 'PENDING_COLLECTOR_DECISION') {
            throw ValidationException::withMessages(['claim_request' => 'This proposal is not open for member responses.']);
        }
        if ($request->member->user_id === $member->id || ! $request->ekub->members()->where('user_id', $member->id)->exists()) {
            throw ValidationException::withMessages(['claim_request' => 'Only another enrolled member can respond to this proposal.']);
        }

        $request->responses()->updateOrCreate(
            ['user_id' => $member->id],
            ['response' => $response, 'comment' => $comment],
        );
        app(NotificationService::class)->send($request->ekub->collector, 'Member responded to claim proposal', 'A member registered a response to a specific-round proposal.', 'CLAIM_RESPONSE', $request->id);
    }

    public function decide(ClaimRequest $claimRequest, User $collector, string $decision, ?string $reason = null, ?string $resolutionMethod = null): ClaimRequest
    {
        return DB::transaction(function () use ($claimRequest, $collector, $decision, $reason, $resolutionMethod): ClaimRequest {
            $request = ClaimRequest::query()->with('ekub', 'member.user', 'responses')->lockForUpdate()->findOrFail($claimRequest->id);
            $ekub = Ekub::query()->lockForUpdate()->findOrFail($request->ekub_id);
            if (! $collector->isCollector() || $ekub->collector_id !== $collector->id) {
                throw ValidationException::withMessages(['collector' => 'You cannot decide requests for this Ekub.']);
            }
            if ($request->status !== 'PENDING_COLLECTOR_DECISION') {
                throw ValidationException::withMessages(['claim_request' => 'This request has already been decided.']);
            }
            if ($decision === 'REJECT' && trim((string) $reason) === '') {
                throw ValidationException::withMessages(['reason' => 'A rejection reason is required.']);
            }

            if ($decision === 'REJECT') {
                $request->update(['status' => 'REJECTED', 'collector_decision_reason' => $reason, 'decided_by' => $collector->id, 'decided_at' => now()]);
                app(NotificationService::class)->send($request->member->user, 'Claim request rejected', "Your request was rejected: {$reason}", 'CLAIM_DECISION', $request->id);
                return $request->refresh();
            }
            if ($decision !== 'APPROVE') {
                throw ValidationException::withMessages(['decision' => 'Choose approve or reject.']);
            }

            if ($request->request_type === 'SPECIFIC_ROUND') {
                $disputed = $request->responses->contains(fn ($entry) => in_array($entry->response, ['INTERESTED', 'DISAGREE'], true));
                if ($disputed) {
                    if (! in_array($resolutionMethod, ['ALL_ELIGIBLE', 'REQUESTERS_ONLY'], true)) {
                        throw ValidationException::withMessages(['resolution_method' => 'Choose a draw among all eligible members or only members requesting this round.']);
                    }
                    $request->update([
                        'status' => 'DRAW_REQUIRED', 'resolution_method' => $resolutionMethod,
                        'resolved_round' => $request->requested_round, 'collector_decision_reason' => $reason,
                        'decided_by' => $collector->id, 'decided_at' => now(),
                    ]);
                    app(NotificationService::class)->send($request->member->user, 'Claim proposal disputed', 'The collector approved a draw for the requested round. The collector will run it using the selected eligible pool.', 'CLAIM_DECISION', $request->id);
                    return $request->refresh();
                }

                $draw = app(DrawService::class)->recordDirect($ekub->id, $request->requested_round, $collector, $request->member->user_id, 'DIRECT_AGREEMENT', 'Approved specific-round request with no recorded disagreement.');
                $request->update(['status' => 'AGREED', 'resolved_round' => $request->requested_round, 'draw_id' => $draw->id, 'decided_by' => $collector->id, 'decided_at' => now()]);
            } elseif ($request->request_type === 'DEFER_LAST') {
                $acceptedCount = ClaimRequest::query()->where('ekub_id', $ekub->id)->where('request_type', 'DEFER_LAST')->where('status', 'APPROVED')->count();
                $order = $acceptedCount + 1;
                $assignedRounds = $ekub->draws()->pluck('round_number')->map(fn ($round) => (int) $round)->all();
                $reservedRounds = ClaimRequest::query()->where('ekub_id', $ekub->id)
                    ->where('request_type', 'DEFER_LAST')->where('status', 'APPROVED')
                    ->whereNotNull('resolved_round')->pluck('resolved_round')->map(fn ($r) => (int) $r)->all();
                $occupiedRounds = array_unique([...$assignedRounds, ...$reservedRounds]);

                $reservedRound = null;
                for ($candidateRound = $ekub->total_rounds; $candidateRound >= 1; $candidateRound--) {
                    if (! in_array($candidateRound, $occupiedRounds, true)) { $reservedRound = $candidateRound; break; }
                }
                if ($reservedRound === null) {
                    throw ValidationException::withMessages(['claim_request' => 'No claim round remains for another defer-to-last reservation. Reject this request with a reason or agree another round.']);
                }
                $request->member->update(['claim_reservation_order' => $order]);
                $request->update([
                    'status' => 'APPROVED', 'reservation_order' => $order, 'resolved_round' => $reservedRound,
                    'decided_by' => $collector->id, 'decided_at' => now(),
                ]);
                $reason = "Your claim was reserved for round {$reservedRound} (position {$order} in first-come order).";
            } else {
                $request->update(['status' => 'APPROVED', 'decided_by' => $collector->id, 'decided_at' => now()]);
                $reason = 'You will be skipped only for the requested draw. You remain responsible for this instalment and become eligible for the next draw.';
            }

            app(NotificationService::class)->send($request->member->user, 'Claim request approved', $reason ?: 'Your request was approved.', 'CLAIM_DECISION', $request->id);
            return $request->refresh();
        });
    }

    public function runDisputedDraw(ClaimRequest $claimRequest, User $collector, string $method, bool $overrideUnpaid = false, ?int $selectedWinnerId = null, ?string $notes = null): ClaimRequest
    {
        return DB::transaction(function () use ($claimRequest, $collector, $method, $overrideUnpaid, $selectedWinnerId, $notes): ClaimRequest {
            $request = ClaimRequest::query()->with('ekub', 'member')->lockForUpdate()->findOrFail($claimRequest->id);
            if ($request->status !== 'DRAW_REQUIRED' || $request->ekub->collector_id !== $collector->id) {
                throw ValidationException::withMessages(['claim_request' => 'This request is not waiting for its disputed draw.']);
            }

            $pool = null;
            if ($request->resolution_method === 'REQUESTERS_ONLY') {
                $pool = ClaimRequest::query()->where('ekub_id', $request->ekub_id)
                    ->where('request_type', 'SPECIFIC_ROUND')->where('requested_round', $request->resolved_round)
                    ->whereIn('status', ['PENDING_COLLECTOR_DECISION', 'DRAW_REQUIRED'])
                    ->with('member:id,user_id')->get()->pluck('member.user_id')->push($request->member->user_id)->unique()->values()->all();
                $interested = $request->responses()->where('response', 'INTERESTED')->pluck('user_id')->all();
                $pool = array_values(array_unique([...$pool, ...$interested]));
            }

            $draw = app(DrawService::class)->run(
                $request->ekub_id, $request->resolved_round, $collector, $method,
                $overrideUnpaid, $selectedWinnerId, $notes ?: 'Draw following a disputed specific-round claim request.', $pool,
            );
            $request->update(['status' => 'DRAW_COMPLETE', 'draw_id' => $draw->id]);
            return $request->refresh();
        });
    }
}
