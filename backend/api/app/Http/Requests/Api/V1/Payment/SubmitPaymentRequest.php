<?php

namespace App\Http\Requests\Api\V1\Payment;

use Illuminate\Foundation\Http\FormRequest;

class SubmitPaymentRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->role === 'MEMBER';
    }

    public function rules(): array
    {
        return [
            'submitted_amount' => ['required', 'numeric', 'gt:0', 'decimal:0,2'],
            'payment_method' => ['required', 'string', 'max:40'],
            'transaction_ref' => ['nullable', 'string', 'max:255'],
            'receipt' => ['required', 'image', 'mimes:jpg,jpeg,png,webp', 'max:2048'],
        ];
    }
}
