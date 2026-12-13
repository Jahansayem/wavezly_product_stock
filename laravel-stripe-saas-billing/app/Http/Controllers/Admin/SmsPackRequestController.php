<?php

namespace App\Http\Controllers\Admin;

use App\Exceptions\SupabaseAdminConfigurationException;
use App\Http\Controllers\Controller;
use App\Services\SupabaseAdminService;
use Illuminate\Http\Client\RequestException;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Inertia\Inertia;
use Inertia\Response;

/**
 * SMS pack purchases from the Halkhata app: the shop pays by bKash/Nagad
 * and enters the transaction id; an admin checks the payment here and
 * approves (SMS credits are added) or rejects it.
 */
class SmsPackRequestController extends Controller
{
    public const STATUSES = ['pending', 'approved', 'rejected'];

    public function __construct(protected SupabaseAdminService $supabaseAdminService)
    {
    }

    public function index(Request $request): Response
    {
        $status = $request->query('status', 'pending');
        if (! in_array($status, self::STATUSES, true)) {
            $status = '';
        }

        $requests = [];
        $error = null;

        if ($this->supabaseAdminService->isConfigured()) {
            try {
                $requests = $this->supabaseAdminService->listSmsPackRequests($status);
            } catch (RequestException $exception) {
                $error = 'Could not load SMS pack requests from Supabase.';
            }
        }

        return Inertia::render('Admin/SmsPackRequests/Index', [
            'requests' => $requests,
            'filters' => ['status' => $status],
            'statuses' => self::STATUSES,
            'loadError' => $error,
            'supabaseAdmin' => [
                'configured' => $this->supabaseAdminService->isConfigured(),
                'missing' => $this->supabaseAdminService->missingConfiguration(),
            ],
        ]);
    }

    public function approve(string $smsPackRequest): RedirectResponse
    {
        try {
            $balance = $this->supabaseAdminService->approveSmsPackRequest($smsPackRequest);
        } catch (SupabaseAdminConfigurationException $exception) {
            return back()->with('warning', $exception->getMessage());
        } catch (RequestException $exception) {
            return back()->with('error', $this->supabaseError($exception, 'Could not approve the request.'));
        }

        return back()->with('success', "SMS pack approved. New SMS balance: {$balance}.");
    }

    public function reject(Request $request, string $smsPackRequest): RedirectResponse
    {
        $data = $request->validate([
            'note' => ['nullable', 'string', 'max:500'],
        ]);

        try {
            $this->supabaseAdminService->rejectSmsPackRequest($smsPackRequest, $data['note'] ?? null);
        } catch (SupabaseAdminConfigurationException $exception) {
            return back()->with('warning', $exception->getMessage());
        } catch (RequestException $exception) {
            return back()->with('error', $this->supabaseError($exception, 'Could not reject the request.'));
        }

        return back()->with('success', 'SMS pack request rejected.');
    }

    protected function supabaseError(RequestException $exception, string $fallback): string
    {
        $message = $exception->response?->json('message');

        return is_string($message) && $message !== '' ? $message : $fallback;
    }
}
