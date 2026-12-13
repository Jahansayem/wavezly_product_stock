<?php

namespace Tests\Feature\Admin;

use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use Inertia\Testing\AssertableInertia as Assert;
use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

class TrainingCallsTest extends TestCase
{
    private const BASE = 'https://api.example.test';

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'services.supabase.url' => self::BASE,
            'services.supabase.service_role_key' => 'service-role-test',
        ]);
    }

    private function booking(array $overrides = []): array
    {
        return array_merge([
            'id' => 'b-1',
            'user_id' => 'u-1',
            'shop_id' => 's-1',
            'phone' => '+8801711111111',
            'status' => 'requested',
            'slot_id' => 'slot-1',
            'slot_date' => '2026-12-15',
            'slot_start' => '15:00:00',
            'slot_end' => '17:00:00',
            'note' => 'Sales and dues',
            'scheduled_at' => null,
            'admin_note' => null,
            'handled_by' => null,
            'cancelled_by' => null,
            'created_at' => '2026-12-13T04:00:00+00:00',
            'updated_at' => '2026-12-13T04:00:00+00:00',
        ], $overrides);
    }

    private function fakeSupabase(?array $bookings = null): void
    {
        $bookings ??= [$this->booking()];

        Http::fake([
            self::BASE.'/rest/v1/training_bookings*' => function (Request $request) use ($bookings) {
                if ($request->method() !== 'GET') {
                    return Http::response(null, 204);
                }
                parse_str(parse_url($request->url(), PHP_URL_QUERY) ?? '', $query);
                $rows = ($query['select'] ?? '') === 'id' ? array_slice($bookings, 0, 1) : $bookings;

                return Http::response($rows, 200, ['Content-Range' => '0-0/'.count($bookings)]);
            },
            self::BASE.'/rest/v1/profiles*' => Http::response([
                ['id' => 'u-1', 'name' => 'Abdur Rahman', 'phone' => '01711111111'],
            ]),
            self::BASE.'/rest/v1/user_business_profiles*' => Http::response([
                ['id' => 's-1', 'user_id' => 'u-1', 'shop_name' => 'Rahman Bakery'],
            ]),
            self::BASE.'/rest/v1/training_call_slots*' => function (Request $request) {
                if ($request->method() !== 'GET') {
                    return Http::response(null, 204);
                }

                return Http::response([
                    ['id' => 'slot-1', 'weekday' => 2, 'start_time' => '15:00:00', 'end_time' => '17:00:00', 'capacity' => 3, 'is_active' => true],
                    ['id' => 'slot-2', 'weekday' => 6, 'start_time' => '10:00:00', 'end_time' => '12:00:00', 'capacity' => 3, 'is_active' => false],
                ]);
            },
        ]);
    }

    #[Test]
    public function index_lists_bookings_with_shop_and_owner(): void
    {
        $this->actingAsAdmin();
        $this->fakeSupabase();

        $this->get(route('admin.training-calls.index'))
            ->assertOk()
            ->assertInertia(fn (Assert $page) => $page
                ->component('Admin/TrainingCalls/Index')
                ->where('bookings.total', 1)
                ->where('bookings.data.0.shop_name', 'Rahman Bakery')
                ->where('bookings.data.0.owner_name', 'Abdur Rahman')
                ->where('counts.requested', 1)
                ->where('loadError', null)
            );
    }

    #[Test]
    public function index_explains_missing_tables(): void
    {
        $this->actingAsAdmin();
        Http::fake([self::BASE.'/*' => Http::response(['message' => 'not found'], 404)]);

        $this->get(route('admin.training-calls.index'))
            ->assertOk()
            ->assertInertia(fn (Assert $page) => $page
                ->where('loadError', fn ($error) => str_contains($error, '20261221_training_call_slots.sql'))
            );
    }

    #[Test]
    public function index_warns_when_supabase_is_not_configured(): void
    {
        $this->actingAsAdmin();
        config(['services.supabase.url' => null, 'services.supabase.service_role_key' => null]);
        Http::fake();

        $this->get(route('admin.training-calls.index'))
            ->assertOk()
            ->assertInertia(fn (Assert $page) => $page->where('supabaseAdmin.configured', false));
        Http::assertNothingSent();
    }

    #[Test]
    public function schedule_stores_the_call_time_in_utc(): void
    {
        $this->actingAsAdmin();
        $this->fakeSupabase();

        $this->post(route('admin.training-calls.schedule', 'b-1'), [
            'call_time' => '2026-12-15T15:30',
            'admin_note' => 'Wants sales',
            'handled_by' => 'Rina',
        ])->assertRedirect()->assertSessionHas('success');

        Http::assertSent(fn (Request $request) => $request->method() === 'PATCH'
            && str_contains($request->url(), 'training_bookings?id=eq.b-1')
            && $request['status'] === 'scheduled'
            && $request['scheduled_at'] === '2026-12-15T09:30:00Z'
            && $request['handled_by'] === 'Rina');
    }

    #[Test]
    public function schedule_requires_a_call_time(): void
    {
        $this->actingAsAdmin();
        $this->fakeSupabase();

        $this->post(route('admin.training-calls.schedule', 'b-1'), ['call_time' => 'tomorrow'])
            ->assertSessionHasErrors('call_time');
    }

    #[Test]
    public function complete_and_cancel_update_the_status(): void
    {
        $this->actingAsAdmin();
        $this->fakeSupabase();

        $this->post(route('admin.training-calls.complete', 'b-1'))->assertSessionHas('success');
        $this->post(route('admin.training-calls.cancel', 'b-1'))->assertSessionHas('success');

        Http::assertSent(fn (Request $request) => $request->method() === 'PATCH' && $request['status'] === 'done');
        Http::assertSent(fn (Request $request) => $request->method() === 'PATCH'
            && $request['status'] === 'cancelled'
            && $request['cancelled_by'] === 'admin');
    }

    #[Test]
    public function slots_page_shows_the_week_and_next_days(): void
    {
        $this->actingAsAdmin();
        $this->fakeSupabase();

        $this->get(route('admin.training-slots.index'))
            ->assertOk()
            ->assertInertia(fn (Assert $page) => $page
                ->component('Admin/TrainingSlots/Index')
                ->has('slots', 2)
                ->has('nextDays', 7)
                ->where('loadError', null)
            );
    }

    #[Test]
    public function slots_can_be_added_toggled_and_deleted(): void
    {
        $this->actingAsAdmin();
        $this->fakeSupabase();

        $this->post(route('admin.training-slots.store'), [
            'weekday' => 0,
            'start_time' => '18:00',
            'end_time' => '20:00',
            'capacity' => 4,
            'is_active' => true,
        ])->assertSessionHas('success');

        $this->post(route('admin.training-slots.toggle', 'slot-1'), ['is_active' => false])
            ->assertSessionHas('success');

        $this->delete(route('admin.training-slots.destroy', 'slot-1'))->assertSessionHas('success');

        Http::assertSent(fn (Request $request) => $request->method() === 'POST'
            && str_contains($request->url(), 'training_call_slots')
            && $request['capacity'] === 4
            && $request['start_time'] === '18:00');
        Http::assertSent(fn (Request $request) => $request->method() === 'PATCH' && $request['is_active'] === false);
        Http::assertSent(fn (Request $request) => $request->method() === 'DELETE');
    }

    #[Test]
    public function a_slot_must_end_after_it_starts(): void
    {
        $this->actingAsAdmin();
        $this->fakeSupabase();

        $this->post(route('admin.training-slots.store'), [
            'weekday' => 0,
            'start_time' => '18:00',
            'end_time' => '17:00',
            'capacity' => 3,
        ])->assertSessionHasErrors('end_time');
    }

    #[Test]
    public function non_admins_cannot_open_training_calls(): void
    {
        $this->actingAsUser();

        $this->get(route('admin.training-calls.index'))->assertStatus(403);
    }
}
