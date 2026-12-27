<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Instalment extends Model
{
    protected $fillable = [
        'ekub_id', 'ekub_member_id', 'user_id', 'round_number', 'due_date',
        'base_amount', 'commission_amount', 'total_amount', 'status', 'paid_at',
    ];

    protected function casts(): array
    {
        return [
            'due_date' => 'date', 'paid_at' => 'datetime', 'base_amount' => 'decimal:2',
            'commission_amount' => 'decimal:2', 'total_amount' => 'decimal:2',
        ];
    }

    public function ekub(): BelongsTo { return $this->belongsTo(Ekub::class); }
    public function member(): BelongsTo { return $this->belongsTo(EkubMember::class, 'ekub_member_id'); }
    public function user(): BelongsTo { return $this->belongsTo(User::class); }
    public function submissions(): HasMany { return $this->hasMany(PaymentSubmission::class); }
}
