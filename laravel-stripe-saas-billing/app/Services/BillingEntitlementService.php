<?php

namespace App\Services;

use App\Models\BillingAccount;
use App\Models\BillingSubscription;
use App\Models\EntitlementSyncLog;
use App\Models\Plan;
use App\Models\User;
use Illuminate\Support\Carbon;
use Throwable;

class BillingEntitlementService
{
    public function __construct(
        protected SupabaseAdminService $supabaseAdminService
    ) {
    }

    public function syncOwnersFromSupabase(): int
    {
        $this->supabaseAdminService->ensureConfigured();
        $owners = $this->supabaseAdminService->listOwners();

        foreach ($owners as $owner) {
            $attributes = [
                'owner_name' => $owner['name'] ?? 'Owner',
                'phone' => $owner['phone'] ?? null,
                'shop_name' => $owner['shop_name'] ?? null,
                'staff_count' => $owner['staff_count'] ?? 0,
                'last_synced_at' => now(),
            ];

            if (array_key_exists('email', $owner)) {
                $attributes['email'] = $owner['email'];
            }

            BillingAccount::updateOrCreate(
                ['supabase_user_id' => $owner['id']],
                $attributes
            );
        }

        return count($owners);
    }

    public function startTrial(BillingAccount $account, int $days = 14, ?string $notes = null): BillingSubscription
    {
        $this->supabaseAdminService->ensureConfigured();
        $now = now();
        $trialEndsAt = $now->copy()->addDays($days);

        $subscription = $account->subscriptions()->create([
            'plan_id' => null,
            'status' => BillingAccount::STATUS_TRIALING,
            'source' => 'manual',
            'starts_at' => $now,
            'trial_ends_at' => $trialEndsAt,
            'notes' => $notes,
        ]);

        $account->forceFill([
            'status' => BillingAccount::STATUS_TRIALING,
            'current_plan_id' => null,
            'trial_starts_at' => $now,
            'trial_ends_at' => $trialEndsAt,
            'grace_ends_at' => null,
            'subscription_ends_at' => null,
            'read_only' => false,
            'notes' => $notes ?: $account->notes,
        ])->save();

        $this->syncAccount($account->fresh(['currentPlan']));

        return $subscription;
    }

    public function activatePlan(
        BillingAccount $account,
        Plan $plan,
        ?int $durationDays = 30,
        ?string $notes = null
    ): BillingSubscription {
        $this->supabaseAdminService->ensureConfigured();
        $now = now();
        $endsAt = $durationDays ? $now->copy()->addDays($durationDays) : null;

        $subscription = $account->subscriptions()->create([
            'plan_id' => $plan->id,
            'status' => BillingAccount::STATUS_ACTIVE,
            'source' => 'manual',
            'starts_at' => $now,
            'ends_at' => $endsAt,
            'notes' => $notes,
        ]);

        $account->forceFill([
            'status' => BillingAccount::STATUS_ACTIVE,
            'current_plan_id' => $plan->id,
            'trial_starts_at' => null,
            'trial_ends_at' => null,
            'grace_ends_at' => null,
            'subscription_ends_at' => $endsAt,
            'read_only' => false,
            'notes' => $notes ?: $account->notes,
        ])->save();

        $this->syncAccount($account->fresh(['currentPlan']));

        return $subscription;
    }

    public function moveToGrace(BillingAccount $account, int $days = 7, ?string $notes = null): BillingAccount
    {
        $this->supabaseAdminService->ensureConfigured();
        $graceEndsAt = now()->addDays($days);

        $account->forceFill([
            'status' => BillingAccount::STATUS_GRACE,
            'grace_ends_at' => $graceEndsAt,
            'read_only' => false,
            'notes' => $notes ?: $account->notes,
        ])->save();

        $this->closeOpenSubscriptions($account, BillingAccount::STATUS_GRACE, $graceEndsAt, $notes);
        $this->syncAccount($account->fresh(['currentPlan']));

        return $account;
    }

    public function expire(BillingAccount $account, ?string $notes = null): BillingAccount
    {
        $this->supabaseAdminService->ensureConfigured();
        $account->forceFill([
            'status' => BillingAccount::STATUS_EXPIRED,
            'read_only' => true,
            'grace_ends_at' => $account->grace_ends_at ?: now(),
            'notes' => $notes ?: $account->notes,
        ])->save();

        $this->closeOpenSubscriptions($account, BillingAccount::STATUS_EXPIRED, now(), $notes);
        $this->syncAccount($account->fresh(['currentPlan']));

        return $account;
    }

    public function cancel(BillingAccount $account, ?string $notes = null): BillingAccount
    {
        $this->supabaseAdminService->ensureConfigured();
        $account->forceFill([
            'status' => BillingAccount::STATUS_CANCELLED,
            'read_only' => true,
            'subscription_ends_at' => now(),
            'notes' => $notes ?: $account->notes,
        ])->save();

        $this->closeOpenSubscriptions($account, BillingAccount::STATUS_CANCELLED, now(), $notes);
        $this->syncAccount($account->fresh(['currentPlan']));

        return $account;
    }

    public function recordManualPayment(
        BillingAccount $account,
        ?Plan $plan,
        ?int $amount,
        string $currency,
        string $paymentChannel,
        ?string $reference,
        ?string $paidAt,
        ?string $notes,
        User $admin
    ): void {
        $subscription = $account->subscriptions()->latest()->first();

        $account->manualPayments()->create([
            'billing_subscription_id' => $subscription?->id,
            'plan_id' => $plan?->id,
            'amount' => $amount,
            'currency' => $currency,
            'payment_channel' => $paymentChannel,
            'reference' => $reference,
            'status' => 'approved',
            'paid_at' => $paidAt ? Carbon::parse($paidAt) : now(),
            'recorded_by' => $admin->id,
            'notes' => $notes,
        ]);
    }

    public function syncAccount(BillingAccount $account): void
    {
        $this->supabaseAdminService->ensureConfigured();
        $payload = [
            'effective_owner_id' => $account->supabase_user_id,
            'status' => $account->status,
            'plan_code' => $account->currentPlan?->slug,
            'plan_name' => $account->currentPlan?->name,
            'trial_ends_at' => optional($account->trial_ends_at)?->toIso8601String(),
            'grace_ends_at' => optional($account->grace_ends_at)?->toIso8601String(),
            'subscription_ends_at' => optional($account->subscription_ends_at)?->toIso8601String(),
            'read_only' => $account->read_only,
            'support_channel' => $account->support_channel,
            'support_contact' => $account->support_contact,
            'updated_at' => now()->toIso8601String(),
        ];

        try {
            $this->supabaseAdminService->upsertEntitlement($payload);

            $account->forceFill(['last_synced_at' => now()])->save();

            EntitlementSyncLog::create([
                'billing_account_id' => $account->id,
                'supabase_user_id' => $account->supabase_user_id,
                'status' => 'success',
                'payload' => $payload,
                'message' => 'Entitlement synced successfully.',
                'synced_at' => now(),
            ]);
        } catch (Throwable $throwable) {
            EntitlementSyncLog::create([
                'billing_account_id' => $account->id,
                'supabase_user_id' => $account->supabase_user_id,
                'status' => 'failed',
                'payload' => $payload,
                'message' => $throwable->getMessage(),
                'synced_at' => now(),
            ]);

            throw $throwable;
        }
    }

    protected function closeOpenSubscriptions(
        BillingAccount $account,
        string $status,
        Carbon $endsAt,
        ?string $notes
    ): void {
        $account->subscriptions()
            ->where(function ($query) use ($status) {
                $query->whereNull('ends_at')
                    ->orWhere('status', '!=', $status);
            })
            ->get()
            ->each(function (BillingSubscription $subscription) use ($status, $endsAt, $notes) {
                $subscription->update([
                    'status' => $status,
                    'grace_ends_at' => $status === BillingAccount::STATUS_GRACE ? $endsAt : $subscription->grace_ends_at,
                    'ends_at' => $status !== BillingAccount::STATUS_GRACE ? $endsAt : $subscription->ends_at,
                    'notes' => $notes ?: $subscription->notes,
                ]);
            });
    }
}
