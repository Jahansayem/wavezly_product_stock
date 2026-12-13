<?php

use App\Http\Controllers\Admin\AuthController;
use App\Http\Controllers\Admin\BillingAccountController;
use App\Http\Controllers\Admin\DashboardController;
use App\Http\Controllers\Admin\LogController;
use App\Http\Controllers\Admin\PlanController;
use App\Http\Controllers\Admin\SmsPackRequestController;
use App\Http\Controllers\Admin\SubscriptionController;
use App\Http\Controllers\Admin\TrainingCallController;
use App\Http\Controllers\Admin\TrainingSlotController;
use App\Http\Controllers\Admin\UserController;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| Admin Routes
|--------------------------------------------------------------------------
|
| Here is where you can register admin routes for your application.
|
*/

// Admin Auth Routes (guest only)
Route::prefix('admin')->name('admin.')->middleware('guest')->group(function () {
    Route::get('login', [AuthController::class, 'create'])->name('login');
    Route::post('login', [AuthController::class, 'store'])->name('login.store');
});

// Admin Logout (auth only)
Route::prefix('admin')->name('admin.')->middleware('auth')->group(function () {
    Route::post('logout', [AuthController::class, 'destroy'])->name('logout');
});

// Admin Protected Routes (auth + admin)
Route::middleware(['auth', 'admin'])->prefix('admin')->name('admin.')->group(function () {
    // Dashboard
    Route::get('/', function () {
        return redirect()->route('admin.dashboard');
    });
    Route::get('dashboard', [DashboardController::class, 'index'])->name('dashboard');

    // Plans
    Route::resource('plans', PlanController::class);
    Route::post('plans/{plan}/toggle-active', [PlanController::class, 'toggleActive'])->name('plans.toggle-active');

    // Subscriptions
    Route::get('subscriptions', [SubscriptionController::class, 'index'])->name('subscriptions.index');
    Route::get('subscriptions/{subscription}', [SubscriptionController::class, 'show'])->name('subscriptions.show');
    Route::post('subscriptions/{subscription}/cancel', [SubscriptionController::class, 'cancel'])->name('subscriptions.cancel');
    Route::post('subscriptions/{subscription}/refund', [SubscriptionController::class, 'refund'])->name('subscriptions.refund');

    // Users
    Route::get('users', [UserController::class, 'index'])->name('users.index');
    Route::get('users/{user}', [UserController::class, 'show'])->name('users.show');

    // Billing accounts
    Route::get('billing-accounts', [BillingAccountController::class, 'index'])->name('billing-accounts.index');
    Route::get('billing-accounts/{billingAccount}', [BillingAccountController::class, 'show'])->name('billing-accounts.show');
    Route::post('billing-accounts/sync-owners', [BillingAccountController::class, 'syncOwners'])->name('billing-accounts.sync-owners');
    Route::post('billing-accounts/{billingAccount}/start-trial', [BillingAccountController::class, 'startTrial'])->name('billing-accounts.start-trial');
    Route::post('billing-accounts/{billingAccount}/activate', [BillingAccountController::class, 'activate'])->name('billing-accounts.activate');
    Route::post('billing-accounts/{billingAccount}/grace', [BillingAccountController::class, 'moveToGrace'])->name('billing-accounts.grace');
    Route::post('billing-accounts/{billingAccount}/expire', [BillingAccountController::class, 'expire'])->name('billing-accounts.expire');
    Route::post('billing-accounts/{billingAccount}/cancel', [BillingAccountController::class, 'cancel'])->name('billing-accounts.cancel');
    Route::post('billing-accounts/{billingAccount}/sync-entitlement', [BillingAccountController::class, 'syncEntitlement'])->name('billing-accounts.sync-entitlement');
    Route::post('billing-accounts/{billingAccount}/record-payment', [BillingAccountController::class, 'recordPayment'])->name('billing-accounts.record-payment');

    // SMS packs bought in the Halkhata app
    Route::get('sms-pack-requests', [SmsPackRequestController::class, 'index'])->name('sms-pack-requests.index');
    Route::post('sms-pack-requests/{smsPackRequest}/approve', [SmsPackRequestController::class, 'approve'])
        ->whereUuid('smsPackRequest')->name('sms-pack-requests.approve');
    Route::post('sms-pack-requests/{smsPackRequest}/reject', [SmsPackRequestController::class, 'reject'])
        ->whereUuid('smsPackRequest')->name('sms-pack-requests.reject');

    // Training calls (app: যোগাযোগ করুন › স্লট বুক করুন)
    Route::get('training-calls', [TrainingCallController::class, 'index'])->name('training-calls.index');
    Route::post('training-calls/{booking}/schedule', [TrainingCallController::class, 'schedule'])->name('training-calls.schedule');
    Route::post('training-calls/{booking}/complete', [TrainingCallController::class, 'complete'])->name('training-calls.complete');
    Route::post('training-calls/{booking}/cancel', [TrainingCallController::class, 'cancel'])->name('training-calls.cancel');

    // Call slots
    Route::get('training-slots', [TrainingSlotController::class, 'index'])->name('training-slots.index');
    Route::post('training-slots', [TrainingSlotController::class, 'store'])->name('training-slots.store');
    Route::put('training-slots/{slot}', [TrainingSlotController::class, 'update'])->name('training-slots.update');
    Route::post('training-slots/{slot}/toggle', [TrainingSlotController::class, 'toggle'])->name('training-slots.toggle');
    Route::delete('training-slots/{slot}', [TrainingSlotController::class, 'destroy'])->name('training-slots.destroy');

    // Logs
    Route::get('logs/webhooks', [LogController::class, 'webhooks'])->name('logs.webhooks');
    Route::get('logs/payments', [LogController::class, 'payments'])->name('logs.payments');
});
