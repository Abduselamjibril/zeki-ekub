<?php

namespace App\Http\Requests\Api\V1\Claim;

use Illuminate\Foundation\Http\FormRequest;

class RespondClaimRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->role === 'MEMBER';
    }

    public function rules(): array
    {
        return [
            'response' => ['required', 'in:INTERESTED,DISAGREE,NO_OBJECTION'],
            'comment' => ['nullable', 'string', 'max:2000'],
        ];
    }
}
