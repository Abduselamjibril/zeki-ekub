<?php

namespace App\Services;

use App\Models\Ekub;
use App\Models\Instalment;
use App\Models\PaymentSubmission;
use App\Models\User;
use Brick\Math\BigDecimal;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class PaymentService
{
    public function submit(Instalment $instalment, User $member, array $data): PaymentSubmission
    {
        if ($instalment->user_id !== $member->id || $member->role !== 'MEMBER') {
            throw ValidationException::withMessages(['instalment' => 'This instalment does not belong to you.']);
        }

        return DB::transaction(function () use ($instalment, $member, $data): PaymentSubmission {
            $locked = Instalment::query()->lockForUpdate()->findOrFail($instalment->id);
            if (! in_array($locked->status, ['UNPAID', 'OVERDUE', 'REJECTED'], true)) {
                throw ValidationException::withMessages(['instalment' => 'This instalment is not accepting a payment submission.']);
            }

            $submission = PaymentSubmission::query()->create([
                'instalment_id' => $locked->id,
                'user_id' => $member->id,
                'submitted_amount' => $data['submitted_amount'],
                'payment_method' => $data['payment_method'],
                'transaction_ref' => $data['transaction_ref'] ?? null,
                'receipt_image_path' => $data['receipt_image_path'] ?? null,
                'status' => 'PENDING',
            ]);
            $locked->update(['status' => 'PENDING_VERIFICATION']);

            return $submission;
        });
    }

    public function approve(PaymentSubmission $submission, User $collector): PaymentSubmission
    {
        return DB::transaction(function () use ($submission, $collector): PaymentSubmission {
            $locked = PaymentSubmission::query()->lockForUpdate()->findOrFail($submission->id);
            $instalment = Instalment::query()->lockForUpdate()->with('ekub', 'user')->findOrFail($locked->instalment_id);
            $this->assertCollectorOwns($instalment->ekub, $collector);
            if ($locked->user_id !== $instalment->user_id || $locked->status !== 'PENDING' || $instalment->status !== 'PENDING_VERIFICATION') {
                throw ValidationException::withMessages(['submission' => 'This submission is no longer pending.']);
            }
            if (BigDecimal::of((string) $locked->submitted_amount)->compareTo(BigDecimal::of((string) $instalment->total_amount)) !== 0) {
                throw ValidationException::withMessages(['submitted_amount' => 'The submitted amount differs from the scheduled instalment. Reject it with a reason and ask the member to resubmit the correct amount.']);
            }

            $locked->update(['status' => 'APPROVED', 'verified_by' => $collector->id, 'verified_at' => now()]);
            $instalment->update(['status' => 'PAID', 'paid_at' => now()]);
            app(NotificationService::class)->send($instalment->user, 'Payment approved', "Your payment for round {$instalment->round_number} was approved.", 'PAYMENT_APPROVED', $locked->id);
            app(EkubCompletionService::class)->refresh($instalment->ekub);

            return $locked->refresh();
        });
    }

    public function reject(PaymentSubmission $submission, User $collector, string $reason): PaymentSubmission
    {
        return DB::transaction(function () use ($submission, $collector, $reason): PaymentSubmission {
            $locked = PaymentSubmission::query()->lockForUpdate()->findOrFail($submission->id);
            $instalment = Instalment::query()->lockForUpdate()->with('ekub', 'user')->findOrFail($locked->instalment_id);
            $this->assertCollectorOwns($instalment->ekub, $collector);
            if ($locked->user_id !== $instalment->user_id || $locked->status !== 'PENDING' || $instalment->status !== 'PENDING_VERIFICATION') {
                throw ValidationException::withMessages(['submission' => 'This submission is no longer pending.']);
            }
            $locked->update(['status' => 'REJECTED', 'rejection_reason' => $reason, 'verified_by' => $collector->id, 'verified_at' => now()]);
            $instalment->update(['status' => 'REJECTED']);
            app(NotificationService::class)->send($instalment->user, 'Payment needs correction', "Your payment proof for round {$instalment->round_number} was rejected: {$reason}", 'PAYMENT_REJECTED', $locked->id);

            return $locked->refresh();
        });
    }

    public function markCashPaid(Instalment $instalment, User $collector, ?string $reference = null): PaymentSubmission
    {
        return DB::transaction(function () use ($instalment, $collector, $reference): PaymentSubmission {
            $locked = Instalment::query()->lockForUpdate()->with('ekub', 'user')->findOrFail($instalment->id);
            $this->assertCollectorOwns($locked->ekub, $collector);
            if (! in_array($locked->status, ['UNPAID', 'OVERDUE', 'REJECTED'], true)) {
                throw ValidationException::withMessages(['instalment' => 'This instalment cannot be marked as cash paid in its current state.']);
            }
            $submission = PaymentSubmission::query()->create([
                'instalment_id' => $locked->id, 'user_id' => $locked->user_id,
                'submitted_amount' => $locked->total_amount, 'payment_method' => 'CASH',
                'transaction_ref' => $reference, 'status' => 'APPROVED',
                'verified_by' => $collector->id, 'verified_at' => now(),
            ]);
            $locked->update(['status' => 'PAID', 'paid_at' => now()]);
            app(NotificationService::class)->send($locked->user, 'Cash payment recorded', "Your cash payment for round {$locked->round_number} was recorded.", 'PAYMENT_APPROVED', $submission->id);
            app(EkubCompletionService::class)->refresh($locked->ekub);

            return $submission;
        });
    }

    private function assertCollectorOwns(Ekub $ekub, User $collector): void
    {
        if (! $collector->isCollector() || $ekub->collector_id !== $collector->id) {
            throw ValidationException::withMessages(['collector' => 'You cannot review payments for this Ekub.']);
        }
    }
}
