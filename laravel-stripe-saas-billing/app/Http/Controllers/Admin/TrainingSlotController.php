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
 * Call Slots: the weekly windows shops can book a training call in.
 */
class TrainingSlotController extends Controller
{
    public function __construct(protected TrainingCallService $trainingCalls) {}

    public function index(): Response
    {
        $props = [
            'weekdays' => TrainingCallService::WEEKDAYS,
            'slots' => [],
            'nextDays' => [],
            'weekCounts' => [],
            'supabaseAdmin' => [
                'configured' => $this->trainingCalls->isConfigured(),
                'missing' => $this->trainingCalls->missingConfiguration(),
            ],
            'loadError' => null,
        ];

        if ($props['supabaseAdmin']['configured']) {
            try {
                $slots = $this->trainingCalls->slots();
                $counts = $this->trainingCalls->openBookingCounts(7);
                $props['slots'] = $slots;
                $props['nextDays'] = $this->trainingCalls->nextDays($slots, $counts, 7);
                $props['weekCounts'] = collect($counts)->map(fn ($byDate) => array_sum($byDate))->all();
            } catch (RequestException $exception) {
                $props['loadError'] = $exception->response->status() === 404
                    ? 'The training call tables are not on the server yet. Apply the app migrations 20261220_training_bookings.sql and 20261221_training_call_slots.sql.'
                    : 'Supabase request failed ('.$exception->response->status().').';
            }
        }

        return Inertia::render('Admin/TrainingSlots/Index', $props);
    }

    public function store(Request $request): RedirectResponse
    {
        $data = $this->validated($request);

        return $this->run(fn () => $this->trainingCalls->createSlot($data), 'Slot added.');
    }

    public function update(Request $request, string $slot): RedirectResponse
    {
        $data = $this->validated($request);

        return $this->run(fn () => $this->trainingCalls->updateSlot($slot, $data), 'Slot saved.');
    }

    public function toggle(Request $request, string $slot): RedirectResponse
    {
        $data = $request->validate(['is_active' => ['required', 'boolean']]);

        return $this->run(
            fn () => $this->trainingCalls->setSlotActive($slot, (bool) $data['is_active']),
            $data['is_active'] ? 'Slot switched on.' : 'Slot switched off. Existing bookings are kept.'
        );
    }

    public function destroy(string $slot): RedirectResponse
    {
        return $this->run(fn () => $this->trainingCalls->deleteSlot($slot), 'Slot deleted. Existing bookings are kept.');
    }

    protected function validated(Request $request): array
    {
        return $request->validate([
            'weekday' => ['required', 'integer', 'between:0,6'],
            'start_time' => ['required', 'date_format:H:i'],
            'end_time' => ['required', 'date_format:H:i', 'after:start_time'],
            'capacity' => ['required', 'integer', 'between:1,100'],
            'is_active' => ['boolean'],
        ]);
    }

    protected function run(callable $action, string $message): RedirectResponse
    {
        try {
            $action();
        } catch (SupabaseAdminConfigurationException $exception) {
            return back()->with('warning', $exception->getMessage());
        } catch (RequestException $exception) {
            $status = $exception->response->status();
            $text = $status === 409
                ? 'There is already a slot starting at that time on that day.'
                : 'Supabase request failed ('.$status.'): '.($exception->response->json('message') ?? 'unknown error');

            return back()->with('error', $text);
        }

        return back()->with('success', $message);
    }
}
