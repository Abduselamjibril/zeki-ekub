<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class ClaimRequestResponse extends Model
{
    protected $fillable = ['claim_request_id', 'user_id', 'response', 'comment'];
    public function claimRequest(): BelongsTo { return $this->belongsTo(ClaimRequest::class); }
    public function user(): BelongsTo { return $this->belongsTo(User::class); }
}
