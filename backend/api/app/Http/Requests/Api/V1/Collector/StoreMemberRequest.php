<?php

namespace App\Http\Requests\Api\V1\Collector;

use Illuminate\Foundation\Http\FormRequest;

class StoreMemberRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isCollector() ?? false;
    }

    public function rules(): array
    {
        return [
            'full_name' => ['required', 'string', 'max:255'],
            'phone_number' => ['required', 'string', 'max:24'],
            'address' => ['nullable', 'string', 'max:255'],
            'guarantor_name' => ['nullable', 'string', 'max:255'],
            'guarantor_phone' => ['nullable', 'string', 'max:24'],
            'pin' => ['nullable', 'digits_between:4,6'],
            'use_default_pin' => ['required', 'boolean'],
        ];
    }
}
