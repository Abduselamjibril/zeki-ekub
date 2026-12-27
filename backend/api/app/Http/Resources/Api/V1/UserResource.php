<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class UserResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'full_name' => $this->full_name,
            'phone_number' => $this->phone_number,
            'role' => $this->role,
            'address' => $this->when(isset($this->address) || array_key_exists('address', $this->resource->getAttributes()), $this->address),
            'guarantor_name' => $this->when(array_key_exists('guarantor_name', $this->resource->getAttributes()), $this->guarantor_name),
            'guarantor_phone' => $this->when(array_key_exists('guarantor_phone', $this->resource->getAttributes()), $this->guarantor_phone),
            'is_active' => $this->when(array_key_exists('is_active', $this->resource->getAttributes()), $this->is_active),
        ];
    }
}
