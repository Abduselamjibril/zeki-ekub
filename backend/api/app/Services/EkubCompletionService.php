<?php

namespace App\Services;

use App\Models\Ekub;
use Illuminate\Support\Facades\DB;

class EkubCompletionService
{
    public function refresh(Ekub $ekub): void
    {
        DB::transaction(function () use ($ekub): void {
            $locked = Ekub::query()->lockForUpdate()->findOrFail($ekub->id);
            $allPaid = ! $locked->instalments()->where('status', '!=', 'PAID')->exists();
            if (! $allPaid) return;

            if ($locked->type === 'INDIVIDUAL_DAILY_CREDIT') {
                $locked->update(['status' => 'COMPLETED']);
                return;
            }

            $memberCount = $locked->members()->count();
            $claimsComplete = $locked->draws()->count() === $memberCount;
            $currentGroupPayouts = $locked->payouts()->where('payout_type', 'GROUP_CLAIM')->where('status', '!=', 'RESOLUTION_RECORDED');
            $payoutCount = (clone $currentGroupPayouts)->count();
            $payoutsConfirmed = $payoutCount === $memberCount
                && (clone $currentGroupPayouts)->where('status', '!=', 'CONFIRMED')->doesntExist();
            if ($claimsComplete && $payoutsConfirmed) {
                $locked->update(['status' => 'COMPLETED']);
            }
        });
    }
}
