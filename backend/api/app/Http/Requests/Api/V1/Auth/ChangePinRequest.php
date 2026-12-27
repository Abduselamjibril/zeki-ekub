<?php

namespace App\Http\Requests\Api\V1\Auth;

use Illuminate\Foundation\Http\FormRequest;

class ChangePinRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'current_pin' => ['required', 'digits_between:4,6'],
            'new_pin' => ['required', 'digits_between:4,6', 'different:current_pin'],
        ];
    }
}
