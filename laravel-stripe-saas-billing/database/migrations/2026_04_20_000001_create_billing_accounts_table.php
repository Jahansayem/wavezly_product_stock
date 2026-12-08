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
        Schema::create('billing_accounts', function (Blueprint $table) {
            $table->id();
            $table->uuid('supabase_user_id')->unique();
            $table->string('owner_name');
            $table->string('email')->nullable();
            $table->string('phone')->nullable();
            $table->string('shop_name')->nullable();
            $table->unsignedInteger('staff_count')->default(0);
            $table->enum('status', [
                'pending_assignment',
                'trialing',
                'active',
                'grace',
                'expired',
                'cancelled',
            ])->default('pending_assignment');
            $table->foreignId('current_plan_id')->nullable()->constrained('plans')->nullOnDelete();
            $table->timestamp('trial_starts_at')->nullable();
            $table->timestamp('trial_ends_at')->nullable();
            $table->timestamp('grace_ends_at')->nullable();
            $table->timestamp('subscription_ends_at')->nullable();
            $table->boolean('read_only')->default(false);
            $table->string('support_channel')->default('Manual approval');
            $table->string('support_contact')->nullable();
            $table->text('notes')->nullable();
            $table->timestamp('last_synced_at')->nullable();
            $table->timestamps();

            $table->index(['status', 'read_only']);
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('billing_accounts');
    }
};
