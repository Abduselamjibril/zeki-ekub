<?php

namespace App\Services;

use App\Models\Draw;
use App\Models\DrawRound;
use App\Models\Ekub;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class DrawService
{
    public function run(int $ekubId, int $round, User $collector, string $method, bool $overrideUnpaid = false, ?int $selectedWinnerId = null, ?string $notes = null, ?array $restrictedUserIds = null): Draw
    {
        return DB::transaction(function () use ($ekubId, $round, $collector, $method, $overrideUnpaid, $selectedWinnerId, $notes, $restrictedUserIds): Draw {
            $ekub = Ekub::query()->lockForUpdate()->findOrFail($ekubId);

            if (! $collector->isCollector() || $ekub->collector_id !== $collector->id) {
                throw ValidationException::withMessages(['collector' => 'You cannot run a draw for this Ekub.']);
            }
            if ($ekub->type !== 'GROUP_ROTATING' || $ekub->status !== 'ACTIVE') {
                throw ValidationException::withMessages(['ekub' => 'Only active group Ekubs can run draws.']);
            }
            if ($round < 1 || $round > $ekub->total_rounds || Draw::where('ekub_id', $ekubId)->where('round_number', $round)->exists()) {
                throw ValidationException::withMessages(['round' => 'This round is invalid or already has a claim.']);
            }
            if ($method === 'AUTOMATIC' && ! $ekub->automatic_draw_enabled) {
                throw ValidationException::withMessages(['draw_method' => 'Automatic drawing is disabled for this Ekub.']);
            }

            $members = $ekub->members()->with(['instalments' => fn ($query) => $query->where('round_number', $round)])->lockForUpdate()->get();
            $everyonePaid = $members->every(fn ($member) => $member->instalments->first()?->status === 'PAID');
            if (! $everyonePaid && ! $overrideUnpaid) {
                throw ValidationException::withMessages(['round' => 'The round is waiting for all instalments. The collector may explicitly override to draw among eligible paid members.']);
            }

            $skipUserIds = $ekub->claimRequests()->where('request_type', 'SKIP_ROUND')
                ->where('requested_round', $round)->where('status', 'APPROVED')
                ->with('member:id,user_id')->get()->pluck('member.user_id')->all();

            $deferredElsewhereUserIds = $ekub->claimRequests()->where('request_type', 'DEFER_LAST')
                ->where('status', 'APPROVED')->where('resolved_round', '!=', $round)
                ->with('member:id,user_id')->get()->pluck('member.user_id')->all();

            $reservedForThisRoundUserId = $ekub->claimRequests()->where('request_type', 'DEFER_LAST')
                ->where('status', 'APPROVED')->where('resolved_round', $round)
                ->with('member:id,user_id')->first()?->member?->user_id;

            $eligible = $members->filter(fn ($member) =>
                $member->claim_state === 'NOT_CLAIMED'
                && $member->instalments->first()?->status === 'PAID'
                && ! in_array($member->user_id, $skipUserIds, true)
                && ! in_array($member->user_id, $deferredElsewhereUserIds, true)
                && ($reservedForThisRoundUserId === null || $member->user_id === $reservedForThisRoundUserId)
                && ($restrictedUserIds === null || in_array($member->user_id, $restrictedUserIds, true))
            )->values();

            if ($eligible->isEmpty()) {
                throw ValidationException::withMessages(['eligible_pool' => 'There are no eligible paid members for this round.']);
            }

            if ($method === 'MANUAL') {
                $winner = $eligible->firstWhere('user_id', $selectedWinnerId);
                if (! $winner) {
                    throw ValidationException::withMessages(['winner_user_id' => 'The selected winner must be an eligible paid member.']);
                }
            } elseif ($method === 'AUTOMATIC') {
                $winner = $eligible[random_int(0, $eligible->count() - 1)];
            } else {
                throw ValidationException::withMessages(['draw_method' => 'Unsupported draw method.']);
            }

            $claim = Draw::query()->create([
                'ekub_id' => $ekubId,
                'round_number' => $round,
                'winner_user_id' => $winner->user_id,
                'draw_method' => $method,
                'eligible_pool_snapshot' => $eligible->pluck('user_id')->all(),
                'collector_override' => $overrideUnpaid,
                'notes' => $notes,
                'approved_by' => $collector->id,
                'approved_at' => now(),
                'drawn_at' => now(),
            ]);

            $winner->update(['claim_state' => 'WON']);
            DrawRound::query()->where('ekub_id', $ekubId)->where('round_number', $round)
                ->update(['status' => 'COMPLETED', 'draw_id' => $claim->id]);
            app(NotificationService::class)->sendToMany(
                $ekub->members()->with('user')->get()->pluck('user'),
                'Ekub claim result',
                "The claim for round {$round} was awarded to {$winner->user->full_name}.",
                'DRAW_RESULT',
                $claim->id,
            );

            return $claim;
        });
    }

    public function recordDirect(int $ekubId, int $round, User $collector, int $winnerUserId, string $drawMethod, ?string $notes = null): Draw
    {
        return DB::transaction(function () use ($ekubId, $round, $collector, $winnerUserId, $drawMethod, $notes): Draw {
            $ekub = Ekub::query()->lockForUpdate()->findOrFail($ekubId);
            if (! $collector->isCollector() || $ekub->collector_id !== $collector->id || $ekub->type !== 'GROUP_ROTATING') {
                throw ValidationException::withMessages(['collector' => 'You cannot record a direct claim for this Ekub.']);
            }
            if ($round < 1 || $round > $ekub->total_rounds || Draw::where('ekub_id', $ekubId)->where('round_number', $round)->exists()) {
                throw ValidationException::withMessages(['round' => 'This round is invalid or already assigned.']);
            }
            $member = $ekub->members()->where('user_id', $winnerUserId)->lockForUpdate()->first();
            if (! $member || $member->claim_state !== 'NOT_CLAIMED') {
                throw ValidationException::withMessages(['winner_user_id' => 'This member is not available for a claim.']);
            }

            $draw = Draw::query()->create([
                'ekub_id' => $ekub->id, 'round_number' => $round, 'winner_user_id' => $winnerUserId,
                'draw_method' => $drawMethod, 'eligible_pool_snapshot' => [$winnerUserId],
                'notes' => $notes, 'approved_by' => $collector->id, 'approved_at' => now(), 'drawn_at' => now(),
            ]);
            $member->update(['claim_state' => 'WON']);
            DrawRound::query()->where('ekub_id', $ekubId)->where('round_number', $round)
                ->update(['status' => 'COMPLETED', 'draw_id' => $draw->id]);
            app(NotificationService::class)->sendToMany(
                $ekub->members()->with('user')->get()->pluck('user'),
                'Ekub claim assigned',
                "Round {$round} was assigned to {$member->user->full_name} by collector agreement.",
                'DRAW_RESULT',
                $draw->id,
            );

            return $draw;
        });
    }
}
