<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class EkubMember extends Model
{
    protected $fillable = [
        'ekub_id', 'user_id', 'claim_state', 'claim_reservation_order',
        'credit_status', 'credit_amount', 'credit_disbursed_at',
    ];

    protected function casts(): array
    {
        return ['credit_amount' => 'decimal:2', 'credit_disbursed_at' => 'datetime'];
    }

    public function ekub(): BelongsTo { return $this->belongsTo(Ekub::class); }
    public function user(): BelongsTo { return $this->belongsTo(User::class); }
    public function instalments(): HasMany { return $this->hasMany(Instalment::class); }
    public function claimRequests(): HasMany { return $this->hasMany(ClaimRequest::class); }
    public function payouts(): HasMany { return $this->hasMany(Payout::class); }
}
