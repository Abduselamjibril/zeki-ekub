<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Ekub extends Model
{
    protected $fillable = [
        'collector_id', 'name', 'type', 'base_amount', 'commission_type', 'commission_value',
        'frequency', 'custom_interval_days', 'total_rounds', 'start_date', 'status',
        'automatic_draw_enabled', 'draw_schedule', 'draw_reminder_lead_minutes',
    ];

    protected function casts(): array
    {
        return [
            'base_amount' => 'decimal:2', 'commission_value' => 'decimal:2',
            'start_date' => 'date', 'draw_schedule' => 'array',
            'automatic_draw_enabled' => 'boolean',
        ];
    }

    public function collector(): BelongsTo { return $this->belongsTo(User::class, 'collector_id'); }
    public function members(): HasMany { return $this->hasMany(EkubMember::class); }
    public function instalments(): HasMany { return $this->hasMany(Instalment::class); }
    public function draws(): HasMany { return $this->hasMany(Draw::class); }
    public function drawRounds(): HasMany { return $this->hasMany(DrawRound::class); }
    public function claimRequests(): HasMany { return $this->hasMany(ClaimRequest::class); }
    public function payouts(): HasMany { return $this->hasMany(Payout::class); }
}
