<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class EkubMemberResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'ekub_id' => $this->ekub_id,
            'user_id' => $this->user_id,
            'claim_state' => $this->claim_state,
            'claim_reservation_order' => $this->claim_reservation_order,
            'credit_status' => $this->credit_status,
            'credit_amount' => $this->credit_amount !== null ? (string) $this->credit_amount : null,
            'credit_disbursed_at' => $this->credit_disbursed_at?->toISOString(),
            'user' => new UserResource($this->whenLoaded('user')),
            'instalments' => InstalmentResource::collection($this->whenLoaded('instalments')),
        ];
    }
}
