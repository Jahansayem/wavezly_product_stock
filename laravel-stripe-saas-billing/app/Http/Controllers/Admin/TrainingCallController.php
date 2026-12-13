<?php

namespace App\Http\Controllers\Admin;

use App\Exceptions\SupabaseAdminConfigurationException;
use App\Http\Controllers\Controller;
use App\Services\TrainingCallService;
use Illuminate\Http\Client\RequestException;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Inertia\Inertia;
use Inertia\Response;

/**
 * Training Calls: bookings made from the app's "স্লট বুক করুন".
 */
class TrainingCallController extends Controller
{
    public function __construct(protected TrainingCallService $trainingCalls) {}

    public function index(Request $request): Response
    {
        $filters = [
            'status' => $request->string('status')->toString() ?: null,
            'date' => $request->string('date')->toString() ?: null,
            'search' => $request->string('search')->toString() ?: null,
        ];

        $props = [
            'filters' => $filters,
            'statuses' => TrainingCallService::STATUSES,
            'supabaseAdmin' => [
                'configured' => $this->trainingCalls->isConfigured(),
                'missing' => $this->trainingCalls->missingConfiguration(),
            ],
            'bookings' => ['data' => [], 'total' => 0, 'page' => 1, 'per_page' => 20, 'last_page' => 1],
            'counts' => ['all' => 0, 'requested' => 0, 'scheduled' => 0, 'done' => 0, 'cancelled' => 0],
            'stats' => ['requested' => 0, 'today' => 0, 'upcoming' => 0, 'done_this_week' => 0],
            'loadError' => null,
            'adminName' => $request->user()?->name,
        ];

        if ($props['supabaseAdmin']['configured']) {
            try {
                $props['bookings'] = $this->trainingCalls->bookings($filters, (int) $request->integer('page', 1));
                $props['counts'] = $this->trainingCalls->statusCounts($filters);
                $props['stats'] = $this->trainingCalls->stats();
            } catch (RequestException $exception) {
                $props['loadError'] = $this->describe($exception);
            }
        }

        return Inertia::render('Admin/TrainingCalls/Index', $props);
    }

    public function schedule(Request $request, string $booking): RedirectResponse
    {
        $data = $request->validate([
            'call_time' => ['required', 'date_format:Y-m-d\TH:i'],
            'admin_note' => ['nullable', 'string', 'max:1000'],
            'handled_by' => ['nullable', 'string', 'max:100'],
        ]);

        return $this->run(
            fn () => $this->trainingCalls->schedule($booking, $data['call_time'], $data['admin_note'] ?? null, $data['handled_by'] ?? null),
            'Call scheduled.'
        );
    }

    public function complete(Request $request, string $booking): RedirectResponse
    {
        $data = $request->validate([
            'admin_note' => ['nullable', 'string', 'max:1000'],
            'handled_by' => ['nullable', 'string', 'max:100'],
        ]);

        return $this->run(
            fn () => $this->trainingCalls->complete($booking, $data['admin_note'] ?? null, $data['handled_by'] ?? null),
            'Marked as done.'
        );
    }

    public function cancel(Request $request, string $booking): RedirectResponse
    {
        $data = $request->validate([
            'admin_note' => ['nullable', 'string', 'max:1000'],
        ]);

        return $this->run(
            fn () => $this->trainingCalls->cancel($booking, $data['admin_note'] ?? null),
            'Booking cancelled. The slot is free again.'
        );
    }

    protected function run(callable $action, string $message): RedirectResponse
    {
        try {
            $action();
        } catch (SupabaseAdminConfigurationException $exception) {
            return back()->with('warning', $exception->getMessage());
        } catch (RequestException $exception) {
            return back()->with('error', $this->describe($exception));
        }

        return back()->with('success', $message);
    }

    protected function describe(RequestException $exception): string
    {
        if ($exception->response->status() === 404) {
            return 'The training call tables are not on the server yet. Apply the app migrations 20261220_training_bookings.sql and 20261221_training_call_slots.sql.';
        }

        return 'Supabase request failed ('.$exception->response->status().'): '
            .($exception->response->json('message') ?? 'unknown error');
    }
}
