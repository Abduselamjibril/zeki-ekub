<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class CreditRequestResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'ekub_id' => $this->ekub_id,
            'ekub_member_id' => $this->ekub_member_id,
            'origin' => $this->origin,
            'member_approval_status' => $this->member_approval_status,
            'member_approved_at' => $this->member_approved_at?->toISOString(),
            'status' => $this->status,
            'member_note' => $this->member_note,
            'decision_reason' => $this->decision_reason,
            'decided_by' => $this->decided_by,
            'decided_at' => $this->decided_at?->toISOString(),
            'created_at' => $this->created_at?->toISOString(),
            'ekub' => new EkubResource($this->whenLoaded('ekub')),
            'member' => new EkubMemberResource($this->whenLoaded('member')),
        ];
    }
}
