<?php

namespace Tests\Feature\Admin;

use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

class BillingAccountSyncTest extends TestCase
{
    #[Test]
    public function sync_owners_redirects_with_warning_when_supabase_admin_config_is_missing(): void
    {
        $this->actingAsAdmin();

        config([
            'services.supabase.url' => null,
            'services.supabase.service_role_key' => null,
        ]);

        $response = $this->post(route('admin.billing-accounts.sync-owners'));

        $response->assertRedirect()
            ->assertSessionHas(
                'warning',
                'Supabase admin integration is not configured. Add SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY to the Laravel app .env file.'
            );
    }
}
