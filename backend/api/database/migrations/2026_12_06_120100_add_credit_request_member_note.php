<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('credit_requests', function (Blueprint $table): void {
            $table->text('member_note')->nullable()->after('status');
        });
    }

    public function down(): void
    {
        Schema::table('credit_requests', function (Blueprint $table): void {
            $table->dropColumn('member_note');
        });
    }
};
