<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class ClaimRequest extends Model
{
    protected $fillable = [
        'ekub_id', 'ekub_member_id', 'request_type', 'requested_round', 'reservation_order',
        'resolved_round', 'resolution_method', 'draw_id', 'status', 'member_note', 'collector_decision_reason', 'decided_by', 'decided_at',
    ];

    protected function casts(): array { return ['decided_at' => 'datetime']; }
    public function ekub(): BelongsTo { return $this->belongsTo(Ekub::class); }
    public function member(): BelongsTo { return $this->belongsTo(EkubMember::class, 'ekub_member_id'); }
    public function decider(): BelongsTo { return $this->belongsTo(User::class, 'decided_by'); }
    public function draw(): BelongsTo { return $this->belongsTo(Draw::class); }
    public function responses(): HasMany { return $this->hasMany(ClaimRequestResponse::class); }
}
