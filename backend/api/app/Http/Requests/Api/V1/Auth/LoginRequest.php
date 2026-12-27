<?php

namespace App\Http\Requests\Api\V1\Auth;

use Illuminate\Foundation\Http\FormRequest;

class LoginRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'phone_number' => ['required', 'string', 'max:24'],
            'pin' => ['required', 'digits_between:4,6'],
            'device_name' => ['nullable', 'string', 'max:100'],
        ];
    }
}
