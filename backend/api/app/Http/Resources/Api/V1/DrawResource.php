<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class DrawResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'ekub_id' => $this->ekub_id,
            'round_number' => $this->round_number,
            'winner_user_id' => $this->winner_user_id,
            'draw_method' => $this->draw_method,
            'eligible_pool_snapshot' => $this->eligible_pool_snapshot,
            'collector_override' => $this->collector_override,
            'notes' => $this->notes,
            'approved_by' => $this->approved_by,
            'approved_at' => $this->approved_at?->toISOString(),
            'drawn_at' => $this->drawn_at?->toISOString(),
            'payout_status' => $this->whenLoaded('payout', fn () => $this->payout?->status),
            'winner' => new UserResource($this->whenLoaded('winner')),
        ];
    }
}
