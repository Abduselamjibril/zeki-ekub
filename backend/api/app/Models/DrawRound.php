<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class DrawRound extends Model
{
    protected $fillable = [
        'ekub_id', 'round_number', 'scheduled_at', 'status', 'approved_by', 'approved_at',
        'override_unpaid', 'draw_id', 'pre_deadline_sent_at', 'ready_notified_at', 'last_reminded_at',
    ];
    protected function casts(): array
    {
        return [
            'scheduled_at' => 'datetime', 'approved_at' => 'datetime', 'override_unpaid' => 'boolean',
            'pre_deadline_sent_at' => 'datetime', 'ready_notified_at' => 'datetime', 'last_reminded_at' => 'datetime',
        ];
    }
    public function ekub(): BelongsTo { return $this->belongsTo(Ekub::class); }
    public function draw(): BelongsTo { return $this->belongsTo(Draw::class); }
    public function approver(): BelongsTo { return $this->belongsTo(User::class, 'approved_by'); }
}
