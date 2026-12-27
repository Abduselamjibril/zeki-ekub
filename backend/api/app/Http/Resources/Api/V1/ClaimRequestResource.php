<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ClaimRequestResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'ekub_id' => $this->ekub_id,
            'ekub_member_id' => $this->ekub_member_id,
            'request_type' => $this->request_type,
            'requested_round' => $this->requested_round,
            'resolved_round' => $this->resolved_round,
            'reservation_order' => $this->reservation_order,
            'status' => $this->status,
            'resolution_method' => $this->resolution_method,
            'member_note' => $this->member_note,
            'collector_decision_reason' => $this->collector_decision_reason,
            'decided_by' => $this->decided_by,
            'decided_at' => $this->decided_at?->toISOString(),
            'draw_id' => $this->draw_id,
            'created_at' => $this->created_at?->toISOString(),
            'ekub' => new EkubResource($this->whenLoaded('ekub')),
            'member' => new EkubMemberResource($this->whenLoaded('member')),
            'responses' => $this->whenLoaded('responses', fn () => $this->responses->map(fn ($r) => [
                'id' => $r->id,
                'user_id' => $r->user_id,
                'response' => $r->response,
                'comment' => $r->comment,
                'user' => $r->relationLoaded('user') ? new UserResource($r->user) : null,
                'created_at' => $r->created_at?->toISOString(),
            ])),
        ];
    }
}
