<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class PayoutEvent extends Model
{
    protected $fillable = [
        'payout_id', 'actor_user_id', 'event_type', 'reason_or_resolution',
        'record_snapshot', 'corrected_payout_id',
    ];

    protected function casts(): array { return ['record_snapshot' => 'array']; }
    public function payout(): BelongsTo { return $this->belongsTo(Payout::class); }
    public function actor(): BelongsTo { return $this->belongsTo(User::class, 'actor_user_id'); }
    public function correctedPayout(): BelongsTo { return $this->belongsTo(Payout::class, 'corrected_payout_id'); }
}
