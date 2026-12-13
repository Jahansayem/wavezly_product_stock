<?php

namespace App\Services;

use App\Exceptions\SupabaseAdminConfigurationException;
use Illuminate\Http\Client\PendingRequest;
use Illuminate\Support\Facades\Http;

class SupabaseAdminService
{
    public function isConfigured(): bool
    {
        $config = $this->configuration();

        return $config['url'] !== '' && $config['service_role_key'] !== '';
    }

    public function missingConfiguration(): array
    {
        $config = $this->configuration();
        $missing = [];

        if ($config['url'] === '') {
            $missing[] = 'SUPABASE_URL';
        }

        if ($config['service_role_key'] === '') {
            $missing[] = 'SUPABASE_SERVICE_ROLE_KEY';
        }

        return $missing;
    }

    public function ensureConfigured(): void
    {
        if (! $this->isConfigured()) {
            throw SupabaseAdminConfigurationException::missing();
        }
    }

    public function listOwners(): array
    {
        $owners = $this->request()
            ->get('/rest/v1/profiles', [
                'select' => 'id,name,phone,role,owner_id',
                'role' => 'eq.OWNER',
                'order' => 'created_at.desc',
            ])
            ->throw()
            ->json();

        if (! is_array($owners) || $owners === []) {
            return [];
        }

        $ownerIds = collect($owners)->pluck('id')->filter()->values();

        $shopNames = $this->request()
            ->get('/rest/v1/user_business_profiles', [
                'select' => 'user_id,shop_name',
                'user_id' => 'in.('.$ownerIds->implode(',').')',
            ])
            ->throw()
            ->json();

        $staffProfiles = $this->request()
            ->get('/rest/v1/profiles', [
                'select' => 'id,owner_id,role',
                'role' => 'eq.STAFF',
                'owner_id' => 'in.('.$ownerIds->implode(',').')',
            ])
            ->throw()
            ->json();

        $shopNameMap = collect($shopNames)->keyBy('user_id');
        $staffCounts = collect($staffProfiles)
            ->groupBy('owner_id')
            ->map(fn ($profiles) => $profiles->count());

        return collect($owners)->map(function (array $owner) use ($shopNameMap, $staffCounts) {
            $owner['shop_name'] = $shopNameMap->get($owner['id'])['shop_name'] ?? null;
            $owner['staff_count'] = $staffCounts->get($owner['id'], 0);

            return $owner;
        })->all();
    }

    public function upsertEntitlement(array $payload): void
    {
        $this->request()
            ->post('/rest/v1/subscription_entitlements?on_conflict=effective_owner_id', $payload)
            ->throw();
    }

    /**
     * SMS pack purchase requests from the Halkhata app, newest first, with
     * the owner's name, phone and shop name.
     */
    public function listSmsPackRequests(?string $status = null, int $limit = 100): array
    {
        $query = [
            'select' => 'id,owner_id,submitted_by,pack_id,channel_id,pack_title_bn,sms_count,amount_bdt,transaction_id,status,note,reviewed_at,created_at',
            'order' => 'created_at.desc',
            'limit' => $limit,
        ];

        if ($status !== null && $status !== '') {
            $query['status'] = 'eq.'.$status;
        }

        $requests = $this->request()
            ->get('/rest/v1/sms_pack_requests', $query)
            ->throw()
            ->json();

        if (! is_array($requests) || $requests === []) {
            return [];
        }

        $ownerIds = collect($requests)->pluck('owner_id')->filter()->unique()->values();
        $channelIds = collect($requests)->pluck('channel_id')->filter()->unique()->values();

        $owners = collect($this->request()
            ->get('/rest/v1/profiles', [
                'select' => 'id,name,phone',
                'id' => 'in.('.$ownerIds->implode(',').')',
            ])
            ->throw()
            ->json())->keyBy('id');

        $shops = collect($this->request()
            ->get('/rest/v1/user_business_profiles', [
                'select' => 'user_id,shop_name',
                'user_id' => 'in.('.$ownerIds->implode(',').')',
            ])
            ->throw()
            ->json())->keyBy('user_id');

        $channels = collect($this->request()
            ->get('/rest/v1/subscription_payment_channels', [
                'select' => 'id,label_bn,account_number',
                'id' => 'in.('.$channelIds->implode(',').')',
            ])
            ->json() ?? [])->keyBy('id');

        return collect($requests)->map(function (array $request) use ($owners, $shops, $channels) {
            $owner = $owners->get($request['owner_id']);
            $request['owner_name'] = $owner['name'] ?? null;
            $request['owner_phone'] = $owner['phone'] ?? null;
            $request['shop_name'] = $shops->get($request['owner_id'])['shop_name'] ?? null;
            $request['channel_label'] = $channels->get($request['channel_id'])['label_bn'] ?? null;

            return $request;
        })->all();
    }

    /**
     * Approves a pending SMS pack request and adds its SMS to the owner's
     * balance. Returns the new balance.
     */
    public function approveSmsPackRequest(string $requestId): int
    {
        return (int) $this->request()
            ->post('/rest/v1/rpc/approve_sms_pack_request', ['p_request' => $requestId])
            ->throw()
            ->json();
    }

    public function rejectSmsPackRequest(string $requestId, ?string $note = null): void
    {
        $this->request()
            ->post('/rest/v1/rpc/reject_sms_pack_request', [
                'p_request' => $requestId,
                'p_note' => $note,
            ])
            ->throw();
    }

    /**
     * A PostgREST client authorised with the service role (bypasses RLS).
     * Throws SupabaseAdminConfigurationException when not configured.
     */
    public function client(): PendingRequest
    {
        return $this->request();
    }

    protected function request(): PendingRequest
    {
        $this->ensureConfigured();
        $config = $this->configuration();
        $baseUrl = $config['url'];
        $serviceRole = $config['service_role_key'];

        return Http::baseUrl($baseUrl)
            ->acceptJson()
            ->asJson()
            ->withHeaders([
                'apikey' => $serviceRole,
                'Authorization' => 'Bearer '.$serviceRole,
                'Prefer' => 'return=representation,resolution=merge-duplicates',
            ]);
    }

    protected function configuration(): array
    {
        return [
            'url' => rtrim((string) config('services.supabase.url'), '/'),
            'service_role_key' => trim((string) config('services.supabase.service_role_key')),
        ];
    }
}
