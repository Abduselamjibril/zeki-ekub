<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class PaymentSubmissionResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'instalment_id' => $this->instalment_id,
            'user_id' => $this->user_id,
            'submitted_amount' => (string) $this->submitted_amount,
            'payment_method' => $this->payment_method,
            'transaction_ref' => $this->transaction_ref,
            'has_receipt' => ! empty($this->receipt_image_path),
            'status' => $this->status,
            'rejection_reason' => $this->rejection_reason,
            'verified_by' => $this->verified_by,
            'verified_at' => $this->verified_at?->toISOString(),
            'created_at' => $this->created_at?->toISOString(),
            'user' => new UserResource($this->whenLoaded('user')),
            'instalment' => new InstalmentResource($this->whenLoaded('instalment')),
        ];
    }
}
