<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class PaymentSubmission extends Model
{
    protected $fillable = [
        'instalment_id', 'user_id', 'submitted_amount', 'payment_method', 'transaction_ref',
        'receipt_image_path', 'status', 'rejection_reason', 'verified_by', 'verified_at',
    ];

    protected function casts(): array
    {
        return ['submitted_amount' => 'decimal:2', 'verified_at' => 'datetime'];
    }

    public function instalment(): BelongsTo { return $this->belongsTo(Instalment::class); }
    public function user(): BelongsTo { return $this->belongsTo(User::class); }
    public function verifier(): BelongsTo { return $this->belongsTo(User::class, 'verified_by'); }
}
