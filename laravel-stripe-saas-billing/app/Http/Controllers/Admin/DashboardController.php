<?php

namespace App\Http\Controllers\Admin;

use App\Models\BillingAccount;
use App\Http\Controllers\Controller;
use App\Models\PaymentLog;
use App\Models\Plan;
use App\Models\User;
use Inertia\Inertia;
use Inertia\Response;
use Laravel\Cashier\Subscription;

class DashboardController extends Controller
{
    /**
     * Display the admin dashboard.
     */
    public function index(): Response
    {
        $stats = [
            'total_users' => User::where('is_admin', false)->count(),
            'billing_accounts' => BillingAccount::count(),
            'active_billing_accounts' => BillingAccount::whereIn('status', [
                BillingAccount::STATUS_TRIALING,
                BillingAccount::STATUS_ACTIVE,
                BillingAccount::STATUS_GRACE,
            ])->count(),
            'active_subscriptions' => Subscription::where('stripe_status', 'active')->count(),
            'total_plans' => Plan::count(),
            'active_plans' => Plan::where('is_active', true)->count(),
            'monthly_revenue' => PaymentLog::where('action', PaymentLog::ACTION_SUBSCRIBE)
                ->where('status', PaymentLog::STATUS_SUCCESS)
                ->whereMonth('created_at', now()->month)
                ->whereYear('created_at', now()->year)
                ->sum('amount'),
            'recent_payments' => PaymentLog::with('user')
                ->latest()
                ->take(5)
                ->get(),
        ];

        return Inertia::render('Admin/Dashboard', [
            'stats' => $stats,
        ]);
    }
}
