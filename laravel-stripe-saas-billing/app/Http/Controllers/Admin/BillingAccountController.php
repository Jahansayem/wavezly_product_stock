<?php

namespace App\Http\Controllers\Admin;

use App\Exceptions\SupabaseAdminConfigurationException;
use App\Http\Controllers\Controller;
use App\Models\BillingAccount;
use App\Models\Plan;
use App\Services\SupabaseAdminService;
use App\Services\BillingEntitlementService;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Inertia\Inertia;
use Inertia\Response;

class BillingAccountController extends Controller
{
    public function __construct(
        protected BillingEntitlementService $billingEntitlementService,
        protected SupabaseAdminService $supabaseAdminService
    ) {
    }

    public function index(Request $request): Response
    {
        $query = BillingAccount::query()->with('currentPlan');

        if ($request->filled('search')) {
            $search = $request->string('search');

            $query->where(function ($builder) use ($search) {
                $builder
                    ->where('owner_name', 'like', "%{$search}%")
                    ->orWhere('shop_name', 'like', "%{$search}%")
                    ->orWhere('phone', 'like', "%{$search}%")
                    ->orWhere('supabase_user_id', 'like', "%{$search}%");
            });
        }

        if ($request->filled('status')) {
            $query->where('status', $request->string('status'));
        }

        return Inertia::render('Admin/BillingAccounts/Index', [
            'accounts' => $query->latest()->paginate(15)->withQueryString(),
            'filters' => $request->only(['search', 'status']),
            'statuses' => [
                BillingAccount::STATUS_PENDING_ASSIGNMENT,
                BillingAccount::STATUS_TRIALING,
                BillingAccount::STATUS_ACTIVE,
                BillingAccount::STATUS_GRACE,
                BillingAccount::STATUS_EXPIRED,
                BillingAccount::STATUS_CANCELLED,
            ],
            'supabaseAdmin' => $this->supabaseAdminConfig(),
        ]);
    }

    public function show(BillingAccount $billingAccount): Response
    {
        $billingAccount->load([
            'currentPlan',
            'subscriptions.plan',
            'manualPayments.plan',
            'manualPayments.recordedBy',
            'entitlementSyncLogs',
        ]);

        return Inertia::render('Admin/BillingAccounts/Show', [
            'account' => $billingAccount,
            'plans' => Plan::ordered()->get(),
            'supabaseAdmin' => $this->supabaseAdminConfig(),
        ]);
    }

    public function syncOwners(): RedirectResponse
    {
        try {
            $count = $this->billingEntitlementService->syncOwnersFromSupabase();
        } catch (SupabaseAdminConfigurationException $exception) {
            return back()->with('warning', $exception->getMessage());
        }

        return back()->with('success', "Synced {$count} owner accounts from Supabase.");
    }

    public function startTrial(Request $request, BillingAccount $billingAccount): RedirectResponse
    {
        $data = $request->validate([
            'days' => ['nullable', 'integer', 'min:1', 'max:90'],
            'notes' => ['nullable', 'string', 'max:1000'],
        ]);

        try {
            $this->billingEntitlementService->startTrial(
                $billingAccount,
                $data['days'] ?? 14,
                $data['notes'] ?? null
            );
        } catch (SupabaseAdminConfigurationException $exception) {
            return back()->with('warning', $exception->getMessage());
        }

        return back()->with('success', 'Trial started successfully.');
    }

    public function activate(Request $request, BillingAccount $billingAccount): RedirectResponse
    {
        $data = $request->validate([
            'plan_id' => ['required', 'exists:plans,id'],
            'duration_days' => ['nullable', 'integer', 'min:1', 'max:365'],
            'notes' => ['nullable', 'string', 'max:1000'],
            'support_contact' => ['nullable', 'string', 'max:255'],
        ]);

        if (! empty($data['support_contact'])) {
            $billingAccount->update(['support_contact' => $data['support_contact']]);
        }

        $plan = Plan::findOrFail($data['plan_id']);

        try {
            $this->billingEntitlementService->activatePlan(
                $billingAccount,
                $plan,
                $data['duration_days'] ?? 30,
                $data['notes'] ?? null
            );
        } catch (SupabaseAdminConfigurationException $exception) {
            return back()->with('warning', $exception->getMessage());
        }

        return back()->with('success', 'Subscription activated successfully.');
    }

    public function moveToGrace(Request $request, BillingAccount $billingAccount): RedirectResponse
    {
        $data = $request->validate([
            'days' => ['nullable', 'integer', 'min:1', 'max:30'],
            'notes' => ['nullable', 'string', 'max:1000'],
        ]);

        try {
            $this->billingEntitlementService->moveToGrace(
                $billingAccount,
                $data['days'] ?? 7,
                $data['notes'] ?? null
            );
        } catch (SupabaseAdminConfigurationException $exception) {
            return back()->with('warning', $exception->getMessage());
        }

        return back()->with('success', 'Account moved to grace period.');
    }

    public function expire(Request $request, BillingAccount $billingAccount): RedirectResponse
    {
        $data = $request->validate([
            'notes' => ['nullable', 'string', 'max:1000'],
        ]);

        try {
            $this->billingEntitlementService->expire($billingAccount, $data['notes'] ?? null);
        } catch (SupabaseAdminConfigurationException $exception) {
            return back()->with('warning', $exception->getMessage());
        }

        return back()->with('success', 'Account expired and set to read-only.');
    }

    public function cancel(Request $request, BillingAccount $billingAccount): RedirectResponse
    {
        $data = $request->validate([
            'notes' => ['nullable', 'string', 'max:1000'],
        ]);

        try {
            $this->billingEntitlementService->cancel($billingAccount, $data['notes'] ?? null);
        } catch (SupabaseAdminConfigurationException $exception) {
            return back()->with('warning', $exception->getMessage());
        }

        return back()->with('success', 'Subscription cancelled.');
    }

    public function syncEntitlement(BillingAccount $billingAccount): RedirectResponse
    {
        try {
            $this->billingEntitlementService->syncAccount($billingAccount->load('currentPlan'));
        } catch (SupabaseAdminConfigurationException $exception) {
            return back()->with('warning', $exception->getMessage());
        }

        return back()->with('success', 'Entitlement synced to Supabase.');
    }

    public function recordPayment(Request $request, BillingAccount $billingAccount): RedirectResponse
    {
        $data = $request->validate([
            'plan_id' => ['nullable', 'exists:plans,id'],
            'amount' => ['nullable', 'integer', 'min:0'],
            'currency' => ['nullable', 'string', 'max:8'],
            'payment_channel' => ['nullable', 'string', 'max:255'],
            'reference' => ['nullable', 'string', 'max:255'],
            'paid_at' => ['nullable', 'date'],
            'notes' => ['nullable', 'string', 'max:1000'],
        ]);

        $plan = isset($data['plan_id']) ? Plan::find($data['plan_id']) : null;

        $this->billingEntitlementService->recordManualPayment(
            $billingAccount,
            $plan,
            $data['amount'] ?? null,
            $data['currency'] ?? 'BDT',
            $data['payment_channel'] ?? 'manual',
            $data['reference'] ?? null,
            $data['paid_at'] ?? null,
            $data['notes'] ?? null,
            $request->user()
        );

        return back()->with('success', 'Manual payment recorded.');
    }

    protected function supabaseAdminConfig(): array
    {
        return [
            'configured' => $this->supabaseAdminService->isConfigured(),
            'missing' => $this->supabaseAdminService->missingConfiguration(),
        ];
    }
}
