<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Payout extends Model
{
    protected $fillable = [
        'ekub_id', 'ekub_member_id', 'recipient_user_id', 'draw_id', 'credit_request_id',
        'payout_type', 'amount', 'paid_at', 'payment_method', 'transaction_ref', 'slip_path',
        'status', 'recorded_by',
    ];

    protected function casts(): array { return ['amount' => 'decimal:2', 'paid_at' => 'datetime']; }
    public function ekub(): BelongsTo { return $this->belongsTo(Ekub::class); }
    public function member(): BelongsTo { return $this->belongsTo(EkubMember::class, 'ekub_member_id'); }
    public function recipient(): BelongsTo { return $this->belongsTo(User::class, 'recipient_user_id'); }
    public function draw(): BelongsTo { return $this->belongsTo(Draw::class); }
    public function creditRequest(): BelongsTo { return $this->belongsTo(CreditRequest::class); }
    public function events(): HasMany { return $this->hasMany(PayoutEvent::class); }
}
