<?php

use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

Schedule::command('ekub:mark-overdue')->dailyAt('00:05');
Schedule::command('ekub:send-due-reminders')->dailyAt('08:00');
Schedule::command('ekub:process-draw-rounds')->everyMinute();
