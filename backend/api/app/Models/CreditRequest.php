<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasOne;

class CreditRequest extends Model
{
    protected $fillable = [
        'ekub_id', 'ekub_member_id', 'origin', 'member_approval_status', 'member_approved_at',
        'status', 'member_note', 'decision_reason', 'decided_by', 'decided_at',
    ];

    protected function casts(): array
    {
        return ['member_approved_at' => 'datetime', 'decided_at' => 'datetime'];
    }

    public function ekub(): BelongsTo { return $this->belongsTo(Ekub::class); }
    public function member(): BelongsTo { return $this->belongsTo(EkubMember::class, 'ekub_member_id'); }
    public function payout(): HasOne { return $this->hasOne(Payout::class); }
}
