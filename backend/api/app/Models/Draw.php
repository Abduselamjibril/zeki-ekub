<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasOne;

class Draw extends Model
{
    protected $fillable = [
        'ekub_id', 'round_number', 'winner_user_id', 'draw_method', 'eligible_pool_snapshot',
        'collector_override', 'notes', 'approved_by', 'approved_at', 'drawn_at',
    ];

    protected function casts(): array
    {
        return [
            'eligible_pool_snapshot' => 'array', 'collector_override' => 'boolean',
            'approved_at' => 'datetime', 'drawn_at' => 'datetime',
        ];
    }

    public function ekub(): BelongsTo { return $this->belongsTo(Ekub::class); }
    public function winner(): BelongsTo { return $this->belongsTo(User::class, 'winner_user_id'); }
    public function payout(): HasOne { return $this->hasOne(Payout::class)->latestOfMany(); }
}
