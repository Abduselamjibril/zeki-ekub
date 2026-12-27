<?php

namespace App\Console\Commands;

use App\Models\Instalment;
use App\Services\NotificationService;
use Illuminate\Console\Command;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;

class MarkOverdueInstalments extends Command
{
    protected $signature = 'ekub:mark-overdue';
    protected $description = 'Mark past-due unpaid instalments as overdue and notify members.';

    public function handle(NotificationService $notifications): int
    {
        $count = 0;
        Instalment::query()->where('status', 'UNPAID')->whereDate('due_date', '<', Carbon::today())
            ->with('user')->chunkById(100, function ($instalments) use ($notifications, &$count): void {
                foreach ($instalments as $instalment) {
                    DB::transaction(function () use ($instalment, $notifications, &$count): void {
                        $locked = Instalment::query()->lockForUpdate()->find($instalment->id);
                        if (! $locked || $locked->status !== 'UNPAID' || ! $locked->due_date->lt(Carbon::today())) return;
                        $locked->update(['status' => 'OVERDUE']);
                        $notifications->send($locked->user, 'Instalment overdue', "Your Ekub instalment for round {$locked->round_number} is overdue.", 'INSTALMENT_OVERDUE', $locked->id);
                        $count++;
                    });
                }
            });

        $this->info("Marked {$count} instalments overdue.");
        return self::SUCCESS;
    }
}
