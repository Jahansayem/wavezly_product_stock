<?php

namespace App\Services;

use Carbon\CarbonImmutable;
use Illuminate\Http\Client\Response;
use Illuminate\Support\Collection;

/**
 * Training-call bookings and call slots in the app's Supabase
 * (`training_bookings`, `training_call_slots`, see the app migration
 * 20261221_training_call_slots.sql). Uses the service role, so RLS does not
 * apply. All dates are shown and entered in Asia/Dhaka.
 */
class TrainingCallService
{
    public const TIMEZONE = 'Asia/Dhaka';

    public const STATUSES = ['requested', 'scheduled', 'done', 'cancelled'];

    public const OPEN_STATUSES = ['requested', 'scheduled'];

    /** Sunday-first, matching Postgres extract(dow). */
    public const WEEKDAYS = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

    public function __construct(protected SupabaseAdminService $supabase) {}

    public function isConfigured(): bool
    {
        return $this->supabase->isConfigured();
    }

    public function missingConfiguration(): array
    {
        return $this->supabase->missingConfiguration();
    }

    public function now(): CarbonImmutable
    {
        return CarbonImmutable::now(self::TIMEZONE);
    }

    // ------------------------------------------------------------------
    // Bookings
    // ------------------------------------------------------------------

    /**
     * One page of bookings, newest first, with shop and owner details.
     *
     * @param  array{status?: ?string, date?: ?string, search?: ?string}  $filters
     * @return array{data: array, total: int, page: int, per_page: int, last_page: int}
     */
    public function bookings(array $filters, int $page = 1, int $perPage = 20): array
    {
        $page = max(1, $page);
        $query = $this->bookingFilters($filters);

        if ($query === null) {
            return ['data' => [], 'total' => 0, 'page' => 1, 'per_page' => $perPage, 'last_page' => 1];
        }

        $query['select'] = '*';
        $query['order'] = 'created_at.desc';
        $query['limit'] = $perPage;
        $query['offset'] = ($page - 1) * $perPage;

        $response = $this->supabase->client()
            ->withHeaders(['Prefer' => 'count=exact'])
            ->get('/rest/v1/training_bookings', $query)
            ->throw();

        $rows = $response->json() ?? [];
        $total = $this->totalFrom($response, count($rows));

        return [
            'data' => $this->withPeople($rows),
            'total' => $total,
            'page' => $page,
            'per_page' => $perPage,
            'last_page' => max(1, (int) ceil($total / $perPage)),
        ];
    }

    /** Counts for the status tabs: all + each status. */
    public function statusCounts(array $filters): array
    {
        $counts = ['all' => $this->count($this->bookingFilters([...$filters, 'status' => null]))];

        foreach (self::STATUSES as $status) {
            $counts[$status] = $this->count($this->bookingFilters([...$filters, 'status' => $status]));
        }

        return $counts;
    }

    /** The four cards above the table. */
    public function stats(): array
    {
        $now = $this->now();
        $today = $now->toDateString();
        $dayStart = $now->startOfDay()->utc()->format('Y-m-d\TH:i:s\Z');
        $dayEnd = $now->endOfDay()->utc()->format('Y-m-d\TH:i:s\Z');
        // Saturday-first week, as shops in Bangladesh count it.
        $weekStart = $now->startOfDay()->subDays(($now->dayOfWeek + 1) % 7)->utc()->format('Y-m-d\TH:i:s\Z');

        return [
            'requested' => $this->count(['status' => 'eq.requested']),
            'today' => $this->count([
                'status' => 'in.(requested,scheduled)',
                'or' => "(slot_date.eq.{$today},and(scheduled_at.gte.{$dayStart},scheduled_at.lte.{$dayEnd}))",
            ]),
            'upcoming' => $this->count([
                'status' => 'eq.scheduled',
                'scheduled_at' => 'gte.'.$now->utc()->format('Y-m-d\TH:i:s\Z'),
            ]),
            'done_this_week' => $this->count([
                'status' => 'eq.done',
                'updated_at' => 'gte.'.$weekStart,
            ]),
        ];
    }

    public function booking(string $id): ?array
    {
        $rows = $this->supabase->client()
            ->get('/rest/v1/training_bookings', ['id' => 'eq.'.$id, 'select' => '*'])
            ->throw()
            ->json();

        return $rows ? ($this->withPeople($rows)[0] ?? null) : null;
    }

    /** Sets the call time (Dhaka wall time) and marks the booking scheduled. */
    public function schedule(string $id, string $callTime, ?string $adminNote, ?string $handledBy): void
    {
        $at = CarbonImmutable::parse($callTime, self::TIMEZONE)->utc()->format('Y-m-d\TH:i:s\Z');

        $this->patch($id, [
            'status' => 'scheduled',
            'scheduled_at' => $at,
            'admin_note' => $this->blankToNull($adminNote),
            'handled_by' => $this->blankToNull($handledBy),
        ]);
    }

    public function complete(string $id, ?string $adminNote, ?string $handledBy): void
    {
        $this->patch($id, array_filter([
            'status' => 'done',
            'admin_note' => $this->blankToNull($adminNote),
            'handled_by' => $this->blankToNull($handledBy),
        ], fn ($value) => $value !== null));
    }

    public function cancel(string $id, ?string $adminNote): void
    {
        $this->patch($id, array_filter([
            'status' => 'cancelled',
            'cancelled_by' => 'admin',
            'admin_note' => $this->blankToNull($adminNote),
        ], fn ($value) => $value !== null));
    }

    // ------------------------------------------------------------------
    // Slots
    // ------------------------------------------------------------------

    public function slots(): array
    {
        return $this->supabase->client()
            ->get('/rest/v1/training_call_slots', [
                'select' => '*',
                'order' => 'weekday.asc,start_time.asc',
            ])
            ->throw()
            ->json() ?? [];
    }

    public function createSlot(array $data): void
    {
        $this->supabase->client()
            ->withHeaders(['Prefer' => 'return=minimal'])
            ->post('/rest/v1/training_call_slots', $this->slotPayload($data))
            ->throw();
    }

    public function updateSlot(string $id, array $data): void
    {
        $this->supabase->client()
            ->withHeaders(['Prefer' => 'return=minimal'])
            ->patch('/rest/v1/training_call_slots?id=eq.'.$id, $this->slotPayload($data))
            ->throw();
    }

    public function setSlotActive(string $id, bool $active): void
    {
        $this->supabase->client()
            ->withHeaders(['Prefer' => 'return=minimal'])
            ->patch('/rest/v1/training_call_slots?id=eq.'.$id, ['is_active' => $active])
            ->throw();
    }

    public function deleteSlot(string $id): void
    {
        $this->supabase->client()
            ->delete('/rest/v1/training_call_slots?id=eq.'.$id)
            ->throw();
    }

    /**
     * Open bookings per slot and date for the next [days] days (today
     * included): ['slot-id' => ['2026-12-15' => 2, ...]].
     */
    public function openBookingCounts(int $days = 7): array
    {
        $from = $this->now()->toDateString();
        $to = $this->now()->addDays($days - 1)->toDateString();

        $rows = $this->supabase->client()
            ->get('/rest/v1/training_bookings', [
                'select' => 'slot_id,slot_date',
                'status' => 'in.(requested,scheduled)',
                'and' => "(slot_date.gte.{$from},slot_date.lte.{$to})",
                'slot_id' => 'not.is.null',
            ])
            ->throw()
            ->json() ?? [];

        $counts = [];
        foreach ($rows as $row) {
            $counts[$row['slot_id']][$row['slot_date']] = ($counts[$row['slot_id']][$row['slot_date']] ?? 0) + 1;
        }

        return $counts;
    }

    /**
     * The next [days] days with, for each slot window that day, its
     * capacity and how many places are taken.
     */
    public function nextDays(array $slots, array $counts, int $days = 7): array
    {
        $now = $this->now();
        $out = [];

        for ($i = 0; $i < $days; $i++) {
            $day = $now->addDays($i);
            $date = $day->toDateString();
            $windows = collect($slots)
                ->filter(fn ($slot) => (int) $slot['weekday'] === $day->dayOfWeek && $slot['is_active'])
                ->map(fn ($slot) => [
                    'slot_id' => $slot['id'],
                    'start_time' => substr($slot['start_time'], 0, 5),
                    'end_time' => substr($slot['end_time'], 0, 5),
                    'capacity' => (int) $slot['capacity'],
                    'booked' => $counts[$slot['id']][$date] ?? 0,
                    'past' => $i === 0 && substr($slot['end_time'], 0, 5) <= $now->format('H:i'),
                ])
                ->values()
                ->all();

            $out[] = [
                'date' => $date,
                'label' => $day->format('D, j M'),
                'windows' => $windows,
            ];
        }

        return $out;
    }

    // ------------------------------------------------------------------
    // Helpers
    // ------------------------------------------------------------------

    /**
     * PostgREST filters for the list, or null when a search matches nobody.
     */
    protected function bookingFilters(array $filters): ?array
    {
        $query = [];

        $status = $filters['status'] ?? null;
        if ($status && in_array($status, self::STATUSES, true)) {
            $query['status'] = 'eq.'.$status;
        }

        $date = $filters['date'] ?? null;
        if ($date && preg_match('/^\d{4}-\d{2}-\d{2}$/', $date)) {
            $query['slot_date'] = 'eq.'.$date;
        }

        $search = trim((string) ($filters['search'] ?? ''));
        if ($search !== '') {
            $userIds = $this->userIdsMatching($search);
            $term = $this->postgrestLike($search);
            $parts = ["phone.ilike.*{$term}*"];
            if ($userIds !== []) {
                $parts[] = 'user_id.in.('.implode(',', $userIds).')';
            }
            $query['or'] = '('.implode(',', $parts).')';
        }

        return $query;
    }

    /** Owners whose name/phone, or whose shop name, matches. */
    protected function userIdsMatching(string $search): array
    {
        $term = $this->postgrestLike($search);

        $profiles = $this->supabase->client()
            ->get('/rest/v1/profiles', [
                'select' => 'id',
                'or' => "(name.ilike.*{$term}*,phone.ilike.*{$term}*)",
                'limit' => 200,
            ])
            ->throw()
            ->json() ?? [];

        $shops = $this->supabase->client()
            ->get('/rest/v1/user_business_profiles', [
                'select' => 'user_id',
                'shop_name' => "ilike.*{$term}*",
                'limit' => 200,
            ])
            ->throw()
            ->json() ?? [];

        return collect($profiles)->pluck('id')
            ->merge(collect($shops)->pluck('user_id'))
            ->filter()
            ->unique()
            ->values()
            ->all();
    }

    /** Adds shop_name, owner_name and owner_phone to each booking row. */
    protected function withPeople(array $rows): array
    {
        if ($rows === []) {
            return [];
        }

        $userIds = collect($rows)->pluck('user_id')->filter()->unique()->values();
        $shopIds = collect($rows)->pluck('shop_id')->filter()->unique()->values();

        $profiles = $this->keyed('/rest/v1/profiles', 'id,name,phone', 'id', $userIds);
        $shopsById = $this->keyed('/rest/v1/user_business_profiles', 'id,user_id,shop_name', 'id', $shopIds);
        $shopsByUser = $this->keyed('/rest/v1/user_business_profiles', 'id,user_id,shop_name', 'user_id', $userIds);

        return collect($rows)->map(function (array $row) use ($profiles, $shopsById, $shopsByUser) {
            $profile = $profiles->get($row['user_id']);
            $shop = $shopsById->get($row['shop_id'] ?? '') ?? $shopsByUser->get($row['user_id']);

            $row['owner_name'] = $profile['name'] ?? null;
            $row['owner_phone'] = $profile['phone'] ?? null;
            $row['shop_name'] = $shop['shop_name'] ?? null;
            $row['scheduled_at_local'] = $row['scheduled_at'] ?? null
                ? CarbonImmutable::parse($row['scheduled_at'])->setTimezone(self::TIMEZONE)->format('Y-m-d\TH:i')
                : null;

            return $row;
        })->all();
    }

    protected function keyed(string $path, string $select, string $key, Collection $values): Collection
    {
        if ($values->isEmpty()) {
            return collect();
        }

        $rows = $this->supabase->client()
            ->get($path, [
                'select' => $select,
                $key => 'in.('.$values->implode(',').')',
            ])
            ->throw()
            ->json() ?? [];

        return collect($rows)->keyBy($key);
    }

    protected function count(?array $filters): int
    {
        if ($filters === null) {
            return 0;
        }

        $response = $this->supabase->client()
            ->withHeaders(['Prefer' => 'count=exact'])
            ->get('/rest/v1/training_bookings', [...$filters, 'select' => 'id', 'limit' => 1])
            ->throw();

        return $this->totalFrom($response, count($response->json() ?? []));
    }

    /** Total rows from PostgREST's "Content-Range: 0-19/46". */
    protected function totalFrom(Response $response, int $fallback): int
    {
        $range = $response->header('Content-Range');
        if ($range && preg_match('#/(\d+)$#', $range, $match)) {
            return (int) $match[1];
        }

        return $fallback;
    }

    protected function patch(string $id, array $fields): void
    {
        $this->supabase->client()
            ->withHeaders(['Prefer' => 'return=minimal'])
            ->patch('/rest/v1/training_bookings?id=eq.'.$id, $fields)
            ->throw();
    }

    protected function slotPayload(array $data): array
    {
        return [
            'weekday' => (int) $data['weekday'],
            'start_time' => $data['start_time'],
            'end_time' => $data['end_time'],
            'capacity' => (int) $data['capacity'],
            'is_active' => (bool) ($data['is_active'] ?? true),
        ];
    }

    /** Escapes PostgREST's reserved characters in a search term. */
    protected function postgrestLike(string $value): string
    {
        return str_replace([',', '(', ')', '*', '"', '\\'], ' ', $value);
    }

    protected function blankToNull(?string $value): ?string
    {
        $value = trim((string) $value);

        return $value === '' ? null : $value;
    }
}
