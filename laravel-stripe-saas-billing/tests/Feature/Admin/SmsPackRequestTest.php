<?php

namespace Tests\Feature\Admin;

use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use Inertia\Testing\AssertableInertia;
use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

class SmsPackRequestTest extends TestCase
{
    private const REQUEST_ID = '3f0c2d2e-6a8b-4c55-9b1e-1f2a3b4c5d6e';

    private const OWNER_ID = '8a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d';

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'services.supabase.url' => 'https://example.supabase.co',
            'services.supabase.service_role_key' => 'service-role-key',
        ]);
    }

    #[Test]
    public function index_lists_pending_requests_with_owner_and_shop(): void
    {
        $this->actingAsAdmin();

        Http::fake([
            'example.supabase.co/rest/v1/sms_pack_requests*' => Http::response([[
                'id' => self::REQUEST_ID,
                'owner_id' => self::OWNER_ID,
                'submitted_by' => self::OWNER_ID,
                'pack_id' => 'pack-1',
                'channel_id' => 'channel-1',
                'pack_title_bn' => '১০০ এসএমএস',
                'sms_count' => 100,
                'amount_bdt' => 50,
                'transaction_id' => 'TXN123',
                'status' => 'pending',
                'note' => null,
                'reviewed_at' => null,
                'created_at' => '2026-12-10T10:00:00Z',
            ]]),
            'example.supabase.co/rest/v1/profiles*' => Http::response([
                ['id' => self::OWNER_ID, 'name' => 'Rahim', 'phone' => '8801711123456'],
            ]),
            'example.supabase.co/rest/v1/user_business_profiles*' => Http::response([
                ['user_id' => self::OWNER_ID, 'shop_name' => 'Rahim Store'],
            ]),
            'example.supabase.co/rest/v1/subscription_payment_channels*' => Http::response([
                ['id' => 'channel-1', 'label_bn' => 'বিকাশ', 'account_number' => '01700000000'],
            ]),
        ]);

        $this->get(route('admin.sms-pack-requests.index'))
            ->assertOk()
            ->assertInertia(fn (AssertableInertia $page) => $page
                ->component('Admin/SmsPackRequests/Index', false)
                ->where('filters.status', 'pending')
                ->has('requests', 1)
                ->where('requests.0.shop_name', 'Rahim Store')
                ->where('requests.0.owner_name', 'Rahim')
                ->where('requests.0.channel_label', 'বিকাশ'));

        Http::assertSent(fn (Request $request) => str_contains($request->url(), 'sms_pack_requests')
            && str_contains(urldecode($request->url()), 'status=eq.pending'));
    }

    #[Test]
    public function approve_calls_the_rpc_and_reports_the_new_balance(): void
    {
        $this->actingAsAdmin();

        Http::fake([
            'example.supabase.co/rest/v1/rpc/approve_sms_pack_request' => Http::response(110),
        ]);

        $this->from(route('admin.sms-pack-requests.index'))
            ->post(route('admin.sms-pack-requests.approve', self::REQUEST_ID))
            ->assertRedirect(route('admin.sms-pack-requests.index'))
            ->assertSessionHas('success', 'SMS pack approved. New SMS balance: 110.');

        Http::assertSent(fn (Request $request) => str_ends_with($request->url(), '/rest/v1/rpc/approve_sms_pack_request')
            && $request['p_request'] === self::REQUEST_ID
            && $request->hasHeader('Authorization', 'Bearer service-role-key'));
    }

    #[Test]
    public function approve_shows_the_supabase_error_when_the_request_is_not_pending(): void
    {
        $this->actingAsAdmin();

        Http::fake([
            'example.supabase.co/rest/v1/rpc/approve_sms_pack_request' => Http::response(
                ['message' => 'SMS pack request is already approved'],
                400
            ),
        ]);

        $this->from(route('admin.sms-pack-requests.index'))
            ->post(route('admin.sms-pack-requests.approve', self::REQUEST_ID))
            ->assertRedirect()
            ->assertSessionHas('error', 'SMS pack request is already approved');
    }

    #[Test]
    public function reject_sends_the_note(): void
    {
        $this->actingAsAdmin();

        Http::fake([
            'example.supabase.co/rest/v1/rpc/reject_sms_pack_request' => Http::response(null, 204),
        ]);

        $this->from(route('admin.sms-pack-requests.index'))
            ->post(route('admin.sms-pack-requests.reject', self::REQUEST_ID), ['note' => 'Transaction not found'])
            ->assertRedirect()
            ->assertSessionHas('success', 'SMS pack request rejected.');

        Http::assertSent(fn (Request $request) => $request['p_request'] === self::REQUEST_ID
            && $request['p_note'] === 'Transaction not found');
    }

    #[Test]
    public function approve_warns_when_supabase_is_not_configured(): void
    {
        $this->actingAsAdmin();

        config([
            'services.supabase.url' => null,
            'services.supabase.service_role_key' => null,
        ]);

        $this->post(route('admin.sms-pack-requests.approve', self::REQUEST_ID))
            ->assertRedirect()
            ->assertSessionHas(
                'warning',
                'Supabase admin integration is not configured. Add SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY to the Laravel app .env file.'
            );
    }
}
