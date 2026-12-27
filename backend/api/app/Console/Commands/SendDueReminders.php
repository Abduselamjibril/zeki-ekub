<?php

namespace App\Console\Commands;

use App\Models\Instalment;
use App\Services\NotificationService;
use Illuminate\Console\Command;
use Illuminate\Support\Carbon;

class SendDueReminders extends Command
{
    protected $signature = 'ekub:send-due-reminders';
    protected $description = 'Notify members of unpaid instalments due today.';

    public function handle(NotificationService $notifications): int
    {
        $count = 0;
        Instalment::query()->whereIn('status', ['UNPAID', 'OVERDUE'])
            ->whereDate('due_date', Carbon::today())->with('user')->chunkById(100, function ($instalments) use ($notifications, &$count): void {
                foreach ($instalments as $instalment) {
                    $notifications->send($instalment->user, 'Instalment due today', "Your Ekub instalment for round {$instalment->round_number} is due today.", 'INSTALMENT_DUE', $instalment->id);
                    $count++;
                }
            });

        $this->info("Sent {$count} instalment reminders.");
        return self::SUCCESS;
    }
}
