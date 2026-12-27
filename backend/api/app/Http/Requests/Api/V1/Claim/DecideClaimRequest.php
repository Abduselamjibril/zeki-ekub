<?php

namespace App\Http\Requests\Api\V1\Claim;

use Illuminate\Foundation\Http\FormRequest;

class DecideClaimRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isCollector() ?? false;
    }

    public function rules(): array
    {
        return [
            'decision' => ['required', 'in:APPROVE,REJECT'],
            'reason' => ['nullable', 'string', 'min:3', 'max:2000', 'required_if:decision,REJECT'],
            'resolution_method' => ['nullable', 'in:ALL_ELIGIBLE,REQUESTERS_ONLY'],
        ];
    }
}
