<?php

namespace App\Services;

use App\Models\Ekub;
use App\Models\DrawRound;
use App\Models\Instalment;
use Brick\Math\BigDecimal;
use Brick\Math\RoundingMode;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class EkubScheduleService
{
    public function activate(Ekub $ekub): void
    {
        DB::transaction(function () use ($ekub): void {
            $locked = Ekub::query()->lockForUpdate()->findOrFail($ekub->id);

            if ($locked->status !== 'DRAFT') {
                throw ValidationException::withMessages(['status' => 'Only draft Ekubs can be activated.']);
            }

            $members = $locked->members()->with('user')->get();
            $validCount = $locked->type === 'GROUP_ROTATING'
                ? $members->count() >= 2 && $locked->total_rounds === $members->count()
                : ($locked->type === 'INDIVIDUAL_DAILY_CREDIT' && $members->count() === 1);

            if (! $validCount) {
                throw ValidationException::withMessages(['members' => 'The member count does not meet the requirements for this Ekub type.']);
            }

            if ($locked->frequency === 'CUSTOM' && ! $locked->custom_interval_days) {
                throw ValidationException::withMessages(['custom_interval_days' => 'A custom frequency requires an interval in days.']);
            }

            foreach ($members as $membership) {
                $dueDate = Carbon::parse($locked->start_date)->startOfDay();

                for ($round = 1; $round <= $locked->total_rounds; $round++) {
                    $base = BigDecimal::of((string) $locked->base_amount);
                    $commission = $locked->commission_type === 'PERCENTAGE'
                        ? $base->multipliedBy((string) $locked->commission_value)->dividedBy('100', 2, RoundingMode::HALF_UP)
                        : BigDecimal::of((string) $locked->commission_value)->toScale(2, RoundingMode::HALF_UP);

                    Instalment::query()->create([
                        'ekub_id' => $locked->id,
                        'ekub_member_id' => $membership->id,
                        'user_id' => $membership->user_id,
                        'round_number' => $round,
                        'due_date' => $dueDate->toDateString(),
                        'base_amount' => (string) $base->toScale(2, RoundingMode::HALF_UP),
                        'commission_amount' => (string) $commission,
                        'total_amount' => (string) $base->plus($commission)->toScale(2, RoundingMode::HALF_UP),
                        'status' => 'UNPAID',
                    ]);

                    $dueDate = $this->nextDueDate($dueDate, $locked->frequency, $locked->custom_interval_days);
                }
            }

            if ($locked->type === 'GROUP_ROTATING') {
                for ($round = 1; $round <= $locked->total_rounds; $round++) {
                    $dueDate = Instalment::query()->where('ekub_id', $locked->id)->where('round_number', $round)->value('due_date');
                    DrawRound::query()->create([
                        'ekub_id' => $locked->id,
                        'round_number' => $round,
                        'scheduled_at' => $this->drawScheduledAt($locked, $round, Carbon::parse($dueDate)),
                        'status' => 'WAITING_FOR_PAYMENTS',
                    ]);
                }
            }

            $locked->update(['status' => 'ACTIVE']);
        });
    }

    private function nextDueDate(Carbon $date, string $frequency, ?int $customDays): Carbon
    {
        return match ($frequency) {
            'DAILY' => $date->copy()->addDay(),
            'EVERY_3_DAYS' => $date->copy()->addDays(3),
            'WEEKLY' => $date->copy()->addWeek(),
            'MONTHLY' => $date->copy()->addMonthNoOverflow(),
            'CUSTOM' => $date->copy()->addDays((int) $customDays),
            default => throw ValidationException::withMessages(['frequency' => 'Unsupported frequency.']),
        };
    }

    private function drawScheduledAt(Ekub $ekub, int $round, Carbon $dueDate): Carbon
    {
        $schedule = $ekub->draw_schedule ?? [];
        $configured = $schedule[(string) $round] ?? $schedule[$round] ?? null;
        if (is_array($configured)) $configured = $configured['scheduled_at'] ?? null;
        if (is_string($configured) && $configured !== '') return Carbon::parse($configured);

        return $dueDate->setTime(8, 0);
    }
}
