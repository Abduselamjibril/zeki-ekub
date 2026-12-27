<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class EkubResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $maturityPayoutStatus = null;
        if ($this->type === 'INDIVIDUAL_DAILY_CREDIT' && $this->status === 'COMPLETED') {
            $payout = $this->relationLoaded('payouts')
                ? $this->payouts->whereIn('payout_type', ['MATURITY', 'EARLY_CREDIT'])->where('status', '!=', 'RESOLUTION_RECORDED')->sortByDesc('id')->first()
                : $this->payouts()->whereIn('payout_type', ['MATURITY', 'EARLY_CREDIT'])->where('status', '!=', 'RESOLUTION_RECORDED')->latest('id')->first();
            $maturityPayoutStatus = $payout?->status ?? 'NOT_PAID';
        }

        return [
            'id' => $this->id,
            'collector_id' => $this->collector_id,
            'name' => $this->name,
            'type' => $this->type,
            'base_amount' => (string) $this->base_amount,
            'commission_type' => $this->commission_type,
            'commission_value' => (string) $this->commission_value,
            'frequency' => $this->frequency,
            'custom_interval_days' => $this->custom_interval_days,
            'total_rounds' => $this->total_rounds,
            'start_date' => $this->start_date?->toDateString(),
            'status' => $this->status,
            'automatic_draw_enabled' => $this->automatic_draw_enabled,
            'draw_schedule' => $this->draw_schedule,
            'draw_reminder_lead_minutes' => $this->draw_reminder_lead_minutes,
            'maturity_payout_status' => $this->when($maturityPayoutStatus !== null, $maturityPayoutStatus),
            'members_count' => $this->whenCounted('members'),
            'members' => EkubMemberResource::collection($this->whenLoaded('members')),
            'created_at' => $this->created_at?->toISOString(),
        ];
    }
}
