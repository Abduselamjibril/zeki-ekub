<?php

namespace App\Http\Requests\Api\V1\Payout;

use Illuminate\Foundation\Http\FormRequest;

class RecordPayoutRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isCollector() ?? false;
    }

    public function rules(): array
    {
        return [
            'payout_type' => ['required', 'in:GROUP_CLAIM,EARLY_CREDIT,MATURITY'],
            'amount' => ['required', 'numeric', 'gt:0', 'decimal:0,2'],
            'paid_at' => ['required', 'date'],
            'payment_method' => ['nullable', 'string', 'max:40'],
            'transaction_ref' => ['nullable', 'string', 'max:255'],
            'slip' => ['required', 'image', 'mimes:jpg,jpeg,png,webp', 'max:5120'],
            'draw_id' => ['nullable', 'integer', 'exists:draws,id'],
            'credit_request_id' => ['nullable', 'integer', 'exists:credit_requests,id'],
        ];
    }
}
