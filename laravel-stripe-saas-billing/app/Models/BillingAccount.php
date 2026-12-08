<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class BillingAccount extends Model
{
    use HasFactory;

    public const STATUS_PENDING_ASSIGNMENT = 'pending_assignment';
    public const STATUS_TRIALING = 'trialing';
    public const STATUS_ACTIVE = 'active';
    public const STATUS_GRACE = 'grace';
    public const STATUS_EXPIRED = 'expired';
    public const STATUS_CANCELLED = 'cancelled';

    protected $fillable = [
        'supabase_user_id',
        'owner_name',
        'email',
        'phone',
        'shop_name',
        'staff_count',
        'status',
        'current_plan_id',
        'trial_starts_at',
        'trial_ends_at',
        'grace_ends_at',
        'subscription_ends_at',
        'read_only',
        'support_channel',
        'support_contact',
        'notes',
        'last_synced_at',
    ];

    protected function casts(): array
    {
        return [
            'trial_starts_at' => 'datetime',
            'trial_ends_at' => 'datetime',
            'grace_ends_at' => 'datetime',
            'subscription_ends_at' => 'datetime',
            'last_synced_at' => 'datetime',
            'read_only' => 'boolean',
            'staff_count' => 'integer',
        ];
    }

    public function currentPlan(): BelongsTo
    {
        return $this->belongsTo(Plan::class, 'current_plan_id');
    }

    public function subscriptions(): HasMany
    {
        return $this->hasMany(BillingSubscription::class)->latest();
    }

    public function manualPayments(): HasMany
    {
        return $this->hasMany(ManualPayment::class)->latest('paid_at');
    }

    public function entitlementSyncLogs(): HasMany
    {
        return $this->hasMany(EntitlementSyncLog::class)->latest('synced_at');
    }
}
