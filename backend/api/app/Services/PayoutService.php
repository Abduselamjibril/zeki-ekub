<?php

namespace App\Services;

use App\Models\EkubMember;
use App\Models\CreditRequest;
use App\Models\Draw;
use App\Models\Payout;
use App\Models\PayoutEvent;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class PayoutService
{
    public function record(EkubMember $member, User $collector, array $data): Payout
    {
        if (! $collector->isCollector() || $member->ekub->collector_id !== $collector->id) {
            throw ValidationException::withMessages(['collector' => 'You cannot record a payout for this Ekub.']);
        }

        if ($data['payout_type'] === 'GROUP_CLAIM' && ! Draw::query()
            ->whereKey($data['draw_id'] ?? null)
            ->where('ekub_id', $member->ekub_id)
            ->where('winner_user_id', $member->user_id)
            ->doesntHave('payout')->exists()) {
            throw ValidationException::withMessages(['draw_id' => 'The referenced draw must belong to this recipient and Ekub and must not already be paid.']);
        }

        if ($data['payout_type'] === 'EARLY_CREDIT' && ! CreditRequest::query()
            ->whereKey($data['credit_request_id'] ?? null)
            ->where('ekub_id', $member->ekub_id)
            ->where('ekub_member_id', $member->id)
            ->where('status', 'APPROVED')->exists()) {
            throw ValidationException::withMessages(['credit_request_id' => 'The credit request must be approved for this member and Ekub.']);
        }

        if ($data['payout_type'] === 'MATURITY' && $member->instalments()->where('status', '!=', 'PAID')->exists()) {
            throw ValidationException::withMessages(['payout_type' => 'The maturity payout is available after all instalments are paid.']);
        }

        $activePayouts = Payout::query()->where('ekub_member_id', $member->id)->where('payout_type', $data['payout_type'])
            ->whereNotIn('status', ['RESOLUTION_RECORDED']);
        if ($data['payout_type'] === 'GROUP_CLAIM') $activePayouts->where('draw_id', $data['draw_id'] ?? null);
        if ($data['payout_type'] === 'EARLY_CREDIT') $activePayouts->where('credit_request_id', $data['credit_request_id'] ?? null);
        if ($activePayouts->exists()) {
            throw ValidationException::withMessages(['payout' => 'A payout record already exists for this claim or credit request. Use the dispute correction flow if it needs correction.']);
        }

        return DB::transaction(function () use ($member, $collector, $data): Payout {
            $payout = Payout::query()->create([
                ...$data,
                'ekub_id' => $member->ekub_id,
                'ekub_member_id' => $member->id,
                'recipient_user_id' => $member->user_id,
                'recorded_by' => $collector->id,
                'status' => 'AWAITING_RECIPIENT_CONFIRMATION',
            ]);
            PayoutEvent::query()->create([
                'payout_id' => $payout->id,
                'actor_user_id' => $collector->id,
                'event_type' => 'RECORDED',
                'record_snapshot' => $payout->only(['payout_type', 'amount', 'paid_at', 'payment_method', 'transaction_ref', 'slip_path']),
            ]);
            app(NotificationService::class)->send(
                $member->user,
                'Payout ready to confirm',
                'The collector recorded your payout. Review the amount and payment slip, then confirm or dispute it.',
                'PAYOUT_CONFIRMATION',
                $payout->id,
            );

            if ($payout->payout_type === 'EARLY_CREDIT') {
                $member->update([
                    'credit_status' => 'DISBURSED',
                    'credit_amount' => $payout->amount,
                    'credit_disbursed_at' => $payout->paid_at,
                ]);
                CreditRequest::query()->whereKey($payout->credit_request_id)->update(['status' => 'DISBURSED']);
            }

            return $payout;
        });
    }

    public function confirm(Payout $payout, User $recipient): Payout
    {
        return $this->respond($payout, $recipient, 'CONFIRMED');
    }

    public function dispute(Payout $payout, User $recipient, string $reason): Payout
    {
        return $this->respond($payout, $recipient, 'DISPUTED', $reason);
    }

    public function resolve(Payout $payout, User $collector, string $resolution): Payout
    {
        return DB::transaction(function () use ($payout, $collector, $resolution): Payout {
            $locked = Payout::query()->lockForUpdate()->findOrFail($payout->id);
            if (! $collector->isCollector() || $locked->ekub->collector_id !== $collector->id || $locked->status !== 'DISPUTED') {
                throw ValidationException::withMessages(['payout' => 'Only the Ekub collector can resolve a disputed payout.']);
            }

            $locked->update(['status' => 'RESOLUTION_RECORDED']);
            PayoutEvent::query()->create([
                'payout_id' => $locked->id,
                'actor_user_id' => $collector->id,
                'event_type' => 'RESOLVED',
                'reason_or_resolution' => $resolution,
            ]);
            app(NotificationService::class)->send($locked->recipient, 'Payout dispute resolved', 'The collector recorded a resolution. Review the payout and confirm or dispute the corrected record.', 'PAYOUT_RESOLUTION', $locked->id);

            return $locked->refresh();
        });
    }

    public function correct(Payout $payout, User $collector, array $correction, string $resolution): Payout
    {
        return DB::transaction(function () use ($payout, $collector, $correction, $resolution): Payout {
            $original = Payout::query()->lockForUpdate()->findOrFail($payout->id);
            if (! $collector->isCollector() || $original->ekub->collector_id !== $collector->id
                || ! in_array($original->status, ['DISPUTED', 'RESOLUTION_RECORDED'], true)) {
                throw ValidationException::withMessages(['payout' => 'Only a disputed or resolution-recorded payout can be corrected by the Ekub collector.']);
            }
            if (PayoutEvent::query()->where('payout_id', $original->id)->where('event_type', 'CORRECTED')->exists()) {
                throw ValidationException::withMessages(['payout' => 'A corrected payout record already exists for this payout.']);
            }

            $corrected = Payout::query()->create([
                'ekub_id' => $original->ekub_id,
                'ekub_member_id' => $original->ekub_member_id,
                'recipient_user_id' => $original->recipient_user_id,
                'draw_id' => $original->draw_id,
                'credit_request_id' => $original->credit_request_id,
                'payout_type' => $original->payout_type,
                'amount' => $correction['amount'],
                'paid_at' => $correction['paid_at'],
                'payment_method' => $correction['payment_method'] ?? null,
                'transaction_ref' => $correction['transaction_ref'] ?? null,
                'slip_path' => $correction['slip_path'],
                'status' => 'AWAITING_RECIPIENT_CONFIRMATION',
                'recorded_by' => $collector->id,
            ]);

            $original->update(['status' => 'RESOLUTION_RECORDED']);
            PayoutEvent::query()->create([
                'payout_id' => $original->id, 'actor_user_id' => $collector->id,
                'event_type' => 'RESOLVED', 'reason_or_resolution' => $resolution,
            ]);
            PayoutEvent::query()->create([
                'payout_id' => $original->id, 'actor_user_id' => $collector->id,
                'event_type' => 'CORRECTED', 'reason_or_resolution' => $resolution,
                'record_snapshot' => $corrected->only(['amount', 'paid_at', 'payment_method', 'transaction_ref', 'slip_path']),
                'corrected_payout_id' => $corrected->id,
            ]);
            PayoutEvent::query()->create([
                'payout_id' => $corrected->id, 'actor_user_id' => $collector->id,
                'event_type' => 'RECORDED',
                'record_snapshot' => $corrected->only(['payout_type', 'amount', 'paid_at', 'payment_method', 'transaction_ref', 'slip_path']),
            ]);
            app(NotificationService::class)->send($original->recipient, 'Corrected payout record ready', 'The collector recorded a corrected payout record. Review its details and attached slip, then confirm or dispute it.', 'PAYOUT_CONFIRMATION', $corrected->id);

            return $corrected;
        });
    }

    private function respond(Payout $payout, User $recipient, string $event, ?string $reason = null): Payout
    {
        return DB::transaction(function () use ($payout, $recipient, $event, $reason): Payout {
            $locked = Payout::query()->lockForUpdate()->findOrFail($payout->id);
            $alreadyCorrected = PayoutEvent::query()->where('payout_id', $locked->id)->where('event_type', 'CORRECTED')->exists();
            $validStatus = ! $alreadyCorrected
                && in_array($locked->status, ['AWAITING_RECIPIENT_CONFIRMATION', 'RESOLUTION_RECORDED'], true);

            if ($locked->recipient_user_id !== $recipient->id || ! $validStatus) {
                throw ValidationException::withMessages(['payout' => 'This payout is not awaiting your response.']);
            }
            if ($event === 'DISPUTED' && trim((string) $reason) === '') {
                throw ValidationException::withMessages(['reason' => 'A dispute reason is required.']);
            }

            $locked->update(['status' => $event]);
            PayoutEvent::query()->create([
                'payout_id' => $locked->id,
                'actor_user_id' => $recipient->id,
                'event_type' => $event,
                'reason_or_resolution' => $reason,
            ]);
            if ($event === 'DISPUTED') {
                app(NotificationService::class)->send($locked->ekub->collector, 'Payout disputed', "The recipient disputed the payout: {$reason}", 'PAYOUT_DISPUTED', $locked->id);
            } else {
                app(EkubCompletionService::class)->refresh($locked->ekub);
            }

            return $locked->refresh();
        });
    }
}
