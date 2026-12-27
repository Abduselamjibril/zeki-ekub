<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class InstalmentResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'ekub_id' => $this->ekub_id,
            'ekub_member_id' => $this->ekub_member_id,
            'user_id' => $this->user_id,
            'round_number' => $this->round_number,
            'due_date' => $this->due_date?->toDateString(),
            'base_amount' => (string) $this->base_amount,
            'commission_amount' => (string) $this->commission_amount,
            'total_amount' => (string) $this->total_amount,
            'status' => $this->status,
            'paid_at' => $this->paid_at?->toISOString(),
            'ekub' => new EkubResource($this->whenLoaded('ekub')),
            'user' => new UserResource($this->whenLoaded('user')),
        ];
    }
}
