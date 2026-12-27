<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('claim_requests', function (Blueprint $table): void {
            $table->unsignedInteger('resolved_round')->nullable()->after('requested_round');
            $table->string('resolution_method', 32)->nullable()->after('status');
            $table->foreignId('draw_id')->nullable()->after('decided_by')->constrained('draws');
        });
    }

    public function down(): void
    {
        Schema::table('claim_requests', function (Blueprint $table): void {
            $table->dropForeign(['draw_id']);
            $table->dropColumn(['resolved_round', 'resolution_method', 'draw_id']);
        });
    }
};
