<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('draw_rounds', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('ekub_id')->constrained()->cascadeOnDelete();
            $table->unsignedInteger('round_number');
            $table->dateTime('scheduled_at');
            $table->string('status', 36)->default('WAITING_FOR_PAYMENTS')->index();
            $table->foreignId('approved_by')->nullable()->constrained('users');
            $table->timestamp('approved_at')->nullable();
            $table->boolean('override_unpaid')->default(false);
            $table->foreignId('draw_id')->nullable()->constrained('draws');
            $table->timestamp('pre_deadline_sent_at')->nullable();
            $table->timestamp('ready_notified_at')->nullable();
            $table->timestamp('last_reminded_at')->nullable();
            $table->timestamps();
            $table->unique(['ekub_id', 'round_number']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('draw_rounds');
    }
};
