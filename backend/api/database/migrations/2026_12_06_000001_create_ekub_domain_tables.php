<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('ekubs', function (Blueprint $table) {
            $table->id();
            $table->foreignId('collector_id')->constrained('users');
            $table->string('name');
            $table->string('type', 32);
            $table->decimal('base_amount', 12, 2);
            $table->string('commission_type', 16);
            $table->decimal('commission_value', 10, 2);
            $table->string('frequency', 20);
            $table->unsignedSmallInteger('custom_interval_days')->nullable();
            $table->unsignedInteger('total_rounds');
            $table->date('start_date');
            $table->string('status', 16)->default('DRAFT')->index();
            $table->boolean('automatic_draw_enabled')->default(false);
            $table->json('draw_schedule')->nullable();
            $table->unsignedInteger('draw_reminder_lead_minutes')->default(1440);
            $table->timestamps();
        });

        Schema::create('ekub_members', function (Blueprint $table) {
            $table->id();
            $table->foreignId('ekub_id')->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('claim_state', 32)->default('NOT_CLAIMED')->index();
            $table->unsignedInteger('claim_reservation_order')->nullable();
            $table->string('credit_status', 32)->default('NONE');
            $table->decimal('credit_amount', 12, 2)->nullable();
            $table->timestamp('credit_disbursed_at')->nullable();
            $table->timestamps();
            $table->unique(['ekub_id', 'user_id']);
            $table->index(['ekub_id', 'claim_state']);
        });

        Schema::create('instalments', function (Blueprint $table) {
            $table->id();
            $table->foreignId('ekub_id')->constrained()->cascadeOnDelete();
            $table->foreignId('ekub_member_id')->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->constrained();
            $table->unsignedInteger('round_number');
            $table->date('due_date');
            $table->decimal('base_amount', 12, 2);
            $table->decimal('commission_amount', 12, 2);
            $table->decimal('total_amount', 12, 2);
            $table->string('status', 32)->default('UNPAID');
            $table->timestamp('paid_at')->nullable();
            $table->timestamps();
            $table->unique(['ekub_member_id', 'round_number']);
            $table->index(['ekub_id', 'round_number', 'status']);
            $table->index(['user_id', 'status', 'due_date']);
        });

        Schema::create('payment_submissions', function (Blueprint $table) {
            $table->id();
            $table->foreignId('instalment_id')->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->constrained();
            $table->decimal('submitted_amount', 12, 2);
            $table->string('payment_method', 40);
            $table->string('transaction_ref')->nullable();
            $table->string('receipt_image_path')->nullable();
            $table->string('status', 24)->default('PENDING');
            $table->text('rejection_reason')->nullable();
            $table->foreignId('verified_by')->nullable()->constrained('users');
            $table->timestamp('verified_at')->nullable();
            $table->timestamps();
            $table->index(['instalment_id', 'status']);
        });

        Schema::create('claim_requests', function (Blueprint $table) {
            $table->id();
            $table->foreignId('ekub_id')->constrained()->cascadeOnDelete();
            $table->foreignId('ekub_member_id')->constrained()->cascadeOnDelete();
            $table->string('request_type', 32);
            $table->unsignedInteger('requested_round')->nullable();
            $table->unsignedInteger('reservation_order')->nullable();
            $table->string('status', 32)->default('PENDING_COLLECTOR_DECISION')->index();
            $table->text('member_note')->nullable();
            $table->text('collector_decision_reason')->nullable();
            $table->foreignId('decided_by')->nullable()->constrained('users');
            $table->timestamp('decided_at')->nullable();
            $table->timestamps();
            $table->index(['ekub_id', 'request_type', 'reservation_order']);
        });

        Schema::create('claim_request_responses', function (Blueprint $table) {
            $table->id();
            $table->foreignId('claim_request_id')->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->constrained();
            $table->string('response', 24); // INTERESTED or DISAGREE
            $table->text('comment')->nullable();
            $table->timestamps();
            $table->unique(['claim_request_id', 'user_id']);
        });

        Schema::create('draws', function (Blueprint $table) {
            $table->id();
            $table->foreignId('ekub_id')->constrained()->cascadeOnDelete();
            $table->unsignedInteger('round_number');
            $table->foreignId('winner_user_id')->constrained('users');
            $table->string('draw_method', 32);
            $table->json('eligible_pool_snapshot')->nullable();
            $table->boolean('collector_override')->default(false);
            $table->text('notes')->nullable();
            $table->foreignId('approved_by')->nullable()->constrained('users');
            $table->timestamp('approved_at')->nullable();
            $table->timestamp('drawn_at')->useCurrent();
            $table->timestamps();
            $table->unique(['ekub_id', 'round_number']);
            $table->unique(['ekub_id', 'winner_user_id']);
        });

        Schema::create('credit_requests', function (Blueprint $table) {
            $table->id();
            $table->foreignId('ekub_id')->constrained()->cascadeOnDelete();
            $table->foreignId('ekub_member_id')->constrained()->cascadeOnDelete();
            $table->string('origin', 24); // MEMBER_APP or COLLECTOR_IN_PERSON
            $table->string('member_approval_status', 24)->default('NOT_REQUIRED');
            $table->timestamp('member_approved_at')->nullable();
            $table->string('status', 32)->default('PENDING_COLLECTOR_DECISION')->index();
            $table->text('decision_reason')->nullable();
            $table->foreignId('decided_by')->nullable()->constrained('users');
            $table->timestamp('decided_at')->nullable();
            $table->timestamps();
        });

        Schema::create('payouts', function (Blueprint $table) {
            $table->id();
            $table->foreignId('ekub_id')->constrained()->cascadeOnDelete();
            $table->foreignId('ekub_member_id')->constrained()->cascadeOnDelete();
            $table->foreignId('recipient_user_id')->constrained('users');
            $table->foreignId('draw_id')->nullable()->constrained('draws');
            $table->foreignId('credit_request_id')->nullable()->constrained('credit_requests');
            $table->string('payout_type', 24); // GROUP_CLAIM, EARLY_CREDIT, MATURITY
            $table->decimal('amount', 12, 2);
            $table->dateTime('paid_at');
            $table->string('payment_method', 40)->nullable();
            $table->string('transaction_ref')->nullable();
            $table->string('slip_path');
            $table->string('status', 40)->default('AWAITING_RECIPIENT_CONFIRMATION')->index();
            $table->foreignId('recorded_by')->constrained('users');
            $table->timestamps();
            $table->index(['recipient_user_id', 'status']);
        });

        Schema::create('payout_events', function (Blueprint $table) {
            $table->id();
            $table->foreignId('payout_id')->constrained()->cascadeOnDelete();
            $table->foreignId('actor_user_id')->constrained('users');
            $table->string('event_type', 32); // RECORDED, CONFIRMED, DISPUTED, RESOLVED, CORRECTED
            $table->text('reason_or_resolution')->nullable();
            $table->json('record_snapshot')->nullable();
            $table->foreignId('corrected_payout_id')->nullable()->constrained('payouts');
            $table->timestamps();
        });

        Schema::create('notifications', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('title');
            $table->text('body');
            $table->string('type', 48);
            $table->unsignedBigInteger('reference_id')->nullable();
            $table->boolean('is_read')->default(false);
            $table->timestamps();
            $table->index(['user_id', 'is_read', 'created_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('notifications');
        Schema::dropIfExists('payout_events');
        Schema::dropIfExists('payouts');
        Schema::dropIfExists('credit_requests');
        Schema::dropIfExists('draws');
        Schema::dropIfExists('claim_request_responses');
        Schema::dropIfExists('claim_requests');
        Schema::dropIfExists('payment_submissions');
        Schema::dropIfExists('instalments');
        Schema::dropIfExists('ekub_members');
        Schema::dropIfExists('ekubs');
    }
};
