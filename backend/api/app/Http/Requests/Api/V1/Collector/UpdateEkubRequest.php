<?php

namespace App\Http\Requests\Api\V1\Collector;

use Illuminate\Foundation\Http\FormRequest;

class UpdateEkubRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isCollector() ?? false;
    }

    public function rules(): array
    {
        return [
            'name' => ['sometimes', 'required', 'string', 'max:255'],
            'type' => ['sometimes', 'required', 'in:GROUP_ROTATING,INDIVIDUAL_DAILY_CREDIT'],
            'base_amount' => ['sometimes', 'required', 'numeric', 'gt:0'],
            'commission_type' => ['sometimes', 'required', 'in:PERCENTAGE,FIXED'],
            'commission_value' => ['sometimes', 'required', 'numeric', 'gte:0'],
            'frequency' => ['sometimes', 'required', 'in:DAILY,EVERY_3_DAYS,WEEKLY,MONTHLY,CUSTOM'],
            'custom_interval_days' => ['nullable', 'integer', 'min:1', 'max:365'],
            'total_rounds' => ['sometimes', 'required', 'integer', 'min:1', 'max:10000'],
            'start_date' => ['sometimes', 'required', 'date'],
            'automatic_draw_enabled' => ['sometimes', 'boolean'],
            'draw_schedule' => ['nullable', 'array'],
            'draw_reminder_lead_minutes' => ['sometimes', 'required', 'integer', 'min:1', 'max:43200'],
        ];
    }
}
