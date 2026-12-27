<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class PayoutResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'ekub_id' => $this->ekub_id,
            'ekub_member_id' => $this->ekub_member_id,
            'recipient_user_id' => $this->recipient_user_id,
            'draw_id' => $this->draw_id,
            'credit_request_id' => $this->credit_request_id,
            'payout_type' => $this->payout_type,
            'amount' => (string) $this->amount,
            'paid_at' => $this->paid_at?->toISOString(),
            'payment_method' => $this->payment_method,
            'transaction_ref' => $this->transaction_ref,
            'has_slip' => ! empty($this->slip_path),
            'status' => $this->status,
            'recorded_by' => $this->recorded_by,
            'created_at' => $this->created_at?->toISOString(),
            'ekub' => new EkubResource($this->whenLoaded('ekub')),
            'recipient' => new UserResource($this->whenLoaded('recipient')),
            'events' => $this->whenLoaded('events', fn () => $this->events->map(fn ($e) => [
                'id' => $e->id,
                'event_type' => $e->event_type,
                'reason_or_resolution' => $e->reason_or_resolution,
                'record_snapshot' => $e->record_snapshot,
                'corrected_payout_id' => $e->corrected_payout_id,
                'actor' => $e->relationLoaded('actor') ? new UserResource($e->actor) : null,
                'created_at' => $e->created_at?->toISOString(),
            ])),
        ];
    }
}
