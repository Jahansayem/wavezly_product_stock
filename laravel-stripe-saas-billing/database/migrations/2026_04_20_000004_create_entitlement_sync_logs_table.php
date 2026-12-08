<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::create('entitlement_sync_logs', function (Blueprint $table) {
            $table->id();
            $table->foreignId('billing_account_id')->nullable()->constrained()->nullOnDelete();
            $table->uuid('supabase_user_id')->nullable();
            $table->enum('status', ['success', 'failed']);
            $table->json('payload')->nullable();
            $table->text('message')->nullable();
            $table->timestamp('synced_at');
            $table->timestamps();

            $table->index(['status', 'synced_at']);
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('entitlement_sync_logs');
    }
};
