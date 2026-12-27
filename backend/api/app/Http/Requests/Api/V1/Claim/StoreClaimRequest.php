<?php

namespace App\Http\Requests\Api\V1\Claim;

use Illuminate\Foundation\Http\FormRequest;

class StoreClaimRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->role === 'MEMBER';
    }

    public function rules(): array
    {
        return [
            'request_type' => ['required', 'in:SPECIFIC_ROUND,SKIP_ROUND,DEFER_LAST'],
            'requested_round' => ['nullable', 'integer', 'min:1'],
            'note' => ['nullable', 'string', 'max:2000'],
        ];
    }
}
