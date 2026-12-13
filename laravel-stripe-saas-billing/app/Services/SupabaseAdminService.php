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
