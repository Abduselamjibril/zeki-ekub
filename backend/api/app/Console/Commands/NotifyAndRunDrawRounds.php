<?php

namespace App\Console\Commands;

use App\Models\DrawRound;
use App\Services\DrawService;
use App\Services\NotificationService;
use Illuminate\Console\Command;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Log;
use Illuminate\Validation\ValidationException;

class NotifyAndRunDrawRounds extends Command
{
    protected $signature = 'ekub:process-draw-rounds';
    protected $description = 'Notify collectors about draw deadlines/readiness and run approved automatic draws.';

    public function handle(NotificationService $notifications, DrawService $draws): int
    {
        $now = Carbon::now(config('app.timezone'));
        $rounds = DrawRound::query()->whereHas('ekub', fn ($query) => $query->where('type', 'GROUP_ROTATING')->where('status', 'ACTIVE'))
            ->with('ekub.collector')
            ->where('status', '!=', 'COMPLETED')->get();

        foreach ($rounds as $round) {
            $ekub = $round->ekub;
            $collector = $ekub->collector;
            $members = $ekub->members()->with(['instalments' => fn ($query) => $query->where('round_number', $round->round_number)])->get();
            $paidCount = $members->filter(fn ($member) => $member->instalments->first()?->status === 'PAID')->count();
            $allPaid = $members->count() > 0 && $paidCount === $members->count();

            if (! $round->pre_deadline_sent_at && $now->greaterThanOrEqualTo($round->scheduled_at->copy()->subMinutes($ekub->draw_reminder_lead_minutes))) {
                $mode = $ekub->automatic_draw_enabled ? 'Automatic drawing is enabled, but you must approve this round before it can run.' : 'Automatic drawing is off; start the draw manually when you are ready.';
                $notifications->send($collector, "Round {$round->round_number} draw is approaching", "{$ekub->name}: {$mode}", 'DRAW_DEADLINE', $round->id);
                $round->update(['pre_deadline_sent_at' => $now, 'last_reminded_at' => $now]);
            }

            if ($allPaid && ! $round->ready_notified_at) {
                $mode = $ekub->automatic_draw_enabled ? 'Automatic mode is enabled; approve the draw to let it run at the scheduled time.' : 'Start or record the draw manually.';
                $notifications->send($collector, "Round {$round->round_number} is ready", "All members paid. {$mode}", 'DRAW_READY', $round->id);
                $round->update(['ready_notified_at' => $now, 'last_reminded_at' => $now]);
            }

            $pendingApproval = $round->status !== 'APPROVED_WAITING_FOR_PAYMENTS' && $now->greaterThanOrEqualTo($round->scheduled_at);
            $actionPending = $pendingApproval || $round->status === 'APPROVED_WAITING_FOR_PAYMENTS' && ! $allPaid && ! $round->override_unpaid;
            if ($actionPending && $round->last_reminded_at && $round->last_reminded_at->diffInMinutes($now) >= 15) {
                $message = $pendingApproval
                    ? ($ekub->automatic_draw_enabled
                        ? "Round {$round->round_number} needs your approval. Automatic drawing is enabled; it will run only after you approve."
                        : "Round {$round->round_number} is ready for your manual draw action. Automatic drawing is off.")
                    : "Round {$round->round_number} is approved but waiting for all instalments to be paid. You may override to use eligible paid members only.";
                $notifications->send($collector, 'Draw action still pending', $message, 'DRAW_ACTION_REMINDER', $round->id);
                $round->update(['last_reminded_at' => $now]);
            }

            if ($ekub->automatic_draw_enabled && $round->status === 'APPROVED_WAITING_FOR_PAYMENTS'
                && $now->greaterThanOrEqualTo($round->scheduled_at) && ($allPaid || $round->override_unpaid)) {
                try {
                    $draw = $draws->run($ekub->id, $round->round_number, $collector, 'AUTOMATIC', $round->override_unpaid);
                    $round->update(['status' => 'COMPLETED', 'draw_id' => $draw->id]);
                } catch (ValidationException $exception) {
                    $errors = $exception->errors();
                    if (isset($errors['eligible_pool'])) {
                        $round->update(['status' => 'BLOCKED_EMPTY_POOL']);
                        if (! $round->last_reminded_at || $round->last_reminded_at->diffInMinutes($now) >= 15) {
                            $notifications->send(
                                $collector,
                                "Round {$round->round_number} draw blocked",
                                "{$ekub->name}: No eligible paid members remain for round {$round->round_number}. Review skipped or unpaid members.",
                                'DRAW_BLOCKED',
                                $round->id,
                            );
                            $round->update(['last_reminded_at' => $now]);
                        }
                    }
                    Log::notice('Approved automatic draw could not run yet.', ['draw_round_id' => $round->id, 'errors' => $errors]);
                }
            }
        }

        return self::SUCCESS;
    }
}
