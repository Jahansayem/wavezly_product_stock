import AlertBanner from '@/Components/Admin/AlertBanner';
import SlideOver from '@/Components/Admin/SlideOver';
import AdminLayout from '@/Layouts/AdminLayout';
import { ago, dateTime, dayLabel, relativeDay, windowLabel } from '@/Utils/trainingTime';
import { Head, Link, router, useForm } from '@inertiajs/react';
import { useState } from 'react';

const STATUS_STYLE = {
    requested: 'bg-amber-100 text-amber-800',
    scheduled: 'bg-blue-100 text-blue-800',
    done: 'bg-green-100 text-green-800',
    cancelled: 'bg-gray-100 text-gray-700',
};

const STATUS_LABEL = {
    requested: 'Requested',
    scheduled: 'Scheduled',
    done: 'Done',
    cancelled: 'Cancelled',
};

function StatusBadge({ status }) {
    return (
        <span className={`inline-flex items-center rounded-full px-2.5 py-0.5 text-xs font-medium ${STATUS_STYLE[status] || STATUS_STYLE.cancelled}`}>
            {STATUS_LABEL[status] || status}
        </span>
    );
}

function StatCard({ title, value, tone, icon }) {
    const tones = {
        amber: 'bg-amber-100 text-amber-700',
        blue: 'bg-blue-100 text-blue-700',
        indigo: 'bg-indigo-100 text-indigo-700',
        green: 'bg-green-100 text-green-700',
    };
    return (
        <div className="flex items-center justify-between rounded-lg bg-white p-5 shadow">
            <div>
                <p className="text-sm font-medium text-gray-500">{title}</p>
                <p className="mt-1 text-2xl font-semibold text-gray-900">{value}</p>
            </div>
            <div className={`rounded-lg p-2.5 ${tones[tone]}`}>{icon}</div>
        </div>
    );
}

const Icon = ({ d }) => (
    <svg className="h-5 w-5" fill="none" viewBox="0 0 24 24" stroke="currentColor">
        <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d={d} />
    </svg>
);

function slotText(booking) {
    if (!booking.slot_date) return booking.preferred_time || 'Any time';
    return `${dayLabel(booking.slot_date)} · ${windowLabel(booking.slot_start, booking.slot_end)}`;
}

/** Default call time: the start of the requested window, or now. */
function defaultCallTime(booking) {
    if (booking.scheduled_at_local) return booking.scheduled_at_local;
    if (booking.slot_date && booking.slot_start) {
        return `${booking.slot_date}T${booking.slot_start.slice(0, 5)}`;
    }
    return '';
}

export default function Index({ bookings, counts, stats, filters, statuses, supabaseAdmin, loadError, adminName }) {
    const [search, setSearch] = useState(filters.search || '');
    const [selected, setSelected] = useState(null);

    const go = (changes) => {
        router.get(
            route('admin.training-calls.index'),
            {
                status: filters.status || undefined,
                date: filters.date || undefined,
                search: filters.search || undefined,
                ...changes,
            },
            { preserveState: true, preserveScroll: true, replace: true },
        );
    };

    const tabs = [{ key: null, label: 'All', count: counts.all }].concat(
        statuses.map((status) => ({ key: status, label: STATUS_LABEL[status], count: counts[status] })),
    );

    const quick = (booking, action) => {
        router.post(route(`admin.training-calls.${action}`, booking.id), {}, { preserveScroll: true });
    };

    return (
        <AdminLayout header="Training Calls">
            <Head title="Training Calls" />

            {!supabaseAdmin.configured && (
                <div className="mb-6">
                    <AlertBanner variant="warning" title="Supabase admin integration is not configured">
                        Add {supabaseAdmin.missing.join(' and ')} to the Laravel app `.env` file, then restart the server.
                    </AlertBanner>
                </div>
            )}
            {loadError && (
                <div className="mb-6">
                    <AlertBanner variant="error" title="Could not load training calls">{loadError}</AlertBanner>
                </div>
            )}

            <div className="mb-6 grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
                <StatCard title="New requests" value={stats.requested} tone="amber" icon={<Icon d="M15 17h5l-1.405-1.405A2.032 2.032 0 0118 14.158V11a6.002 6.002 0 00-4-5.659V5a2 2 0 10-4 0v.341C7.67 6.165 6 8.388 6 11v3.159c0 .538-.214 1.055-.595 1.436L4 17h5m6 0v1a3 3 0 11-6 0v-1m6 0H9" />} />
                <StatCard title="Today's calls" value={stats.today} tone="blue" icon={<Icon d="M8 7V3m8 4V3m-9 8h10M5 21h14a2 2 0 002-2V7a2 2 0 00-2-2H5a2 2 0 00-2 2v12a2 2 0 002 2z" />} />
                <StatCard title="Upcoming scheduled" value={stats.upcoming} tone="indigo" icon={<Icon d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z" />} />
                <StatCard title="Done this week" value={stats.done_this_week} tone="green" icon={<Icon d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />} />
            </div>

            <div className="mb-4 flex flex-col gap-3 rounded-lg bg-white p-4 shadow lg:flex-row lg:items-center lg:justify-between">
                <div className="flex flex-wrap gap-1 rounded-lg bg-gray-100 p-1">
                    {tabs.map((tab) => {
                        const active = (filters.status || null) === tab.key;
                        return (
                            <button
                                key={tab.label}
                                type="button"
                                onClick={() => go({ status: tab.key || undefined, page: undefined })}
                                className={`rounded-md px-3 py-1.5 text-sm font-medium ${
                                    active ? 'bg-white text-indigo-700 shadow-sm' : 'text-gray-600 hover:text-gray-900'
                                }`}
                            >
                                {tab.label} <span className="text-gray-400">({tab.count})</span>
                            </button>
                        );
                    })}
                </div>
                <div className="flex flex-wrap items-center gap-2">
                    <label className="flex items-center gap-2 text-sm text-gray-600">
                        Slot date
                        <input
                            type="date"
                            value={filters.date || ''}
                            onChange={(event) => go({ date: event.target.value || undefined, page: undefined })}
                            className="rounded-md border-gray-300 py-1.5 text-sm"
                        />
                    </label>
                    <input
                        value={search}
                        onChange={(event) => setSearch(event.target.value)}
                        onKeyDown={(event) => event.key === 'Enter' && go({ search: search || undefined, page: undefined })}
                        className="w-64 rounded-md border-gray-300 py-1.5 text-sm"
                        placeholder="Search shop, owner or phone"
                    />
                    <Link
                        href={route('admin.training-slots.index')}
                        className="rounded-md border border-gray-300 bg-white px-3 py-1.5 text-sm font-medium text-gray-700 hover:bg-gray-50"
                    >
                        Manage slots
                    </Link>
                </div>
            </div>

            <div className="overflow-hidden rounded-lg bg-white shadow">
                <div className="overflow-x-auto">
                    <table className="min-w-full divide-y divide-gray-200">
                        <thead className="bg-gray-50">
                            <tr>
                                {['Shop / Owner', 'Phone', 'Requested slot', 'Status', 'Call time', 'Requested', ''].map((head) => (
                                    <th key={head} className="px-4 py-3 text-left text-xs font-semibold uppercase tracking-wide text-gray-500">
                                        {head}
                                    </th>
                                ))}
                            </tr>
                        </thead>
                        <tbody className="divide-y divide-gray-200 bg-white">
                            {bookings.data.length === 0 && (
                                <tr>
                                    <td colSpan={7} className="px-4 py-12 text-center text-sm text-gray-500">
                                        No training calls here yet.
                                    </td>
                                </tr>
                            )}
                            {bookings.data.map((booking) => {
                                const phone = booking.phone || booking.owner_phone;
                                const open = booking.status === 'requested' || booking.status === 'scheduled';
                                return (
                                    <tr key={booking.id} className="hover:bg-gray-50">
                                        <td className="px-4 py-4 text-sm">
                                            <button type="button" onClick={() => setSelected(booking)} className="text-left">
                                                <div className="font-medium text-gray-900 hover:text-indigo-600">
                                                    {booking.shop_name || 'Unnamed shop'}
                                                </div>
                                                <div className="text-xs text-gray-500">{booking.owner_name || '—'}</div>
                                            </button>
                                        </td>
                                        <td className="px-4 py-4 text-sm">
                                            {phone ? (
                                                <a href={`tel:${phone}`} className="inline-flex items-center gap-1 text-indigo-600 hover:underline">
                                                    <Icon d="M3 5a2 2 0 012-2h3.28a1 1 0 01.948.684l1.498 4.493a1 1 0 01-.502 1.21l-2.257 1.13a11.042 11.042 0 005.516 5.516l1.13-2.257a1 1 0 011.21-.502l4.493 1.498a1 1 0 01.684.949V19a2 2 0 01-2 2h-1C9.716 21 3 14.284 3 6V5z" />
                                                    {phone}
                                                </a>
                                            ) : '—'}
                                        </td>
                                        <td className="px-4 py-4 text-sm text-gray-700">
                                            <div>{slotText(booking)}</div>
                                            {booking.slot_date && (
                                                <div className="text-xs text-gray-500">{relativeDay(booking.slot_date)}</div>
                                            )}
                                        </td>
                                        <td className="px-4 py-4 text-sm"><StatusBadge status={booking.status} /></td>
                                        <td className="px-4 py-4 text-sm text-gray-700">{booking.scheduled_at ? dateTime(booking.scheduled_at) : '—'}</td>
                                        <td className="px-4 py-4 text-sm text-gray-500">{ago(booking.created_at)}</td>
                                        <td className="whitespace-nowrap px-4 py-4 text-right text-sm">
                                            {open && (
                                                <div className="flex items-center justify-end gap-2">
                                                    <button
                                                        type="button"
                                                        onClick={() => setSelected(booking)}
                                                        className={`rounded-md px-3 py-1.5 text-xs font-medium ${
                                                            booking.status === 'requested'
                                                                ? 'bg-indigo-600 text-white hover:bg-indigo-700'
                                                                : 'border border-gray-300 text-gray-700 hover:bg-gray-50'
                                                        }`}
                                                    >
                                                        {booking.status === 'requested' ? 'Schedule' : 'Reschedule'}
                                                    </button>
                                                    <button
                                                        type="button"
                                                        onClick={() => quick(booking, 'complete')}
                                                        className="rounded-md border border-gray-300 px-3 py-1.5 text-xs font-medium text-gray-700 hover:bg-gray-50"
                                                    >
                                                        Done
                                                    </button>
                                                </div>
                                            )}
                                            {!open && (
                                                <button type="button" onClick={() => setSelected(booking)} className="text-xs font-medium text-indigo-600 hover:underline">
                                                    View
                                                </button>
                                            )}
                                        </td>
                                    </tr>
                                );
                            })}
                        </tbody>
                    </table>
                </div>
                <div className="flex items-center justify-between border-t border-gray-200 px-4 py-3 text-sm text-gray-600">
                    <span>
                        {bookings.total === 0
                            ? 'No results'
                            : `Showing ${(bookings.page - 1) * bookings.per_page + 1}–${Math.min(bookings.page * bookings.per_page, bookings.total)} of ${bookings.total}`}
                    </span>
                    <div className="flex gap-2">
                        <button
                            type="button"
                            disabled={bookings.page <= 1}
                            onClick={() => go({ page: bookings.page - 1 })}
                            className="rounded-md border border-gray-300 px-3 py-1.5 disabled:cursor-not-allowed disabled:opacity-40"
                        >
                            Previous
                        </button>
                        <button
                            type="button"
                            disabled={bookings.page >= bookings.last_page}
                            onClick={() => go({ page: bookings.page + 1 })}
                            className="rounded-md border border-gray-300 px-3 py-1.5 disabled:cursor-not-allowed disabled:opacity-40"
                        >
                            Next
                        </button>
                    </div>
                </div>
            </div>

            {selected && (
                <BookingPanel
                    key={selected.id}
                    booking={selected}
                    adminName={adminName}
                    onClose={() => setSelected(null)}
                />
            )}
        </AdminLayout>
    );
}

function BookingPanel({ booking, adminName, onClose }) {
    const open = booking.status === 'requested' || booking.status === 'scheduled';
    const phone = booking.phone || booking.owner_phone;
    const form = useForm({
        call_time: defaultCallTime(booking),
        admin_note: booking.admin_note || '',
        handled_by: booking.handled_by || adminName || '',
    });
    const options = { preserveScroll: true, onSuccess: onClose };
    const steps = ['requested', 'scheduled', 'done'];
    const reached = booking.status === 'cancelled' ? -1 : steps.indexOf(booking.status);

    return (
        <SlideOver
            open
            title={`Training call – ${booking.shop_name || 'Unnamed shop'}`}
            onClose={onClose}
            footer={open ? (
                <div className="flex items-center justify-between">
                    <button
                        type="button"
                        onClick={() => form.post(route('admin.training-calls.cancel', booking.id), options)}
                        className="text-sm font-medium text-red-600 hover:text-red-700"
                        disabled={form.processing}
                    >
                        Cancel booking
                    </button>
                    <div className="flex gap-2">
                        <button
                            type="button"
                            onClick={() => form.post(route('admin.training-calls.complete', booking.id), options)}
                            className="rounded-md border border-gray-300 px-3 py-2 text-sm font-medium text-gray-700 hover:bg-gray-50"
                            disabled={form.processing}
                        >
                            Mark done
                        </button>
                        <button
                            type="button"
                            onClick={() => form.post(route('admin.training-calls.schedule', booking.id), options)}
                            className="rounded-md bg-indigo-600 px-3 py-2 text-sm font-medium text-white hover:bg-indigo-700 disabled:opacity-50"
                            disabled={form.processing || !form.data.call_time}
                        >
                            Save &amp; schedule
                        </button>
                    </div>
                </div>
            ) : null}
        >
            <div className="space-y-5 text-sm">
                <div>
                    <div className="font-medium text-gray-900">{booking.owner_name || 'Unknown owner'}</div>
                    {phone && (
                        <div className="mt-1 flex items-center gap-2 text-gray-600">
                            {phone}
                            <a href={`tel:${phone}`} className="rounded-md bg-indigo-50 px-2 py-0.5 text-xs font-medium text-indigo-700 hover:bg-indigo-100">
                                Call
                            </a>
                        </div>
                    )}
                </div>

                <div>
                    <div className="text-xs font-semibold uppercase tracking-wide text-gray-500">Requested slot</div>
                    <div className="mt-1 text-gray-900">{slotText(booking)}</div>
                </div>

                {booking.note && (
                    <div>
                        <div className="text-xs font-semibold uppercase tracking-wide text-gray-500">Shop's note</div>
                        <blockquote className="mt-1 rounded-md border-l-4 border-gray-300 bg-gray-50 px-3 py-2 italic text-gray-700">
                            {booking.note}
                        </blockquote>
                    </div>
                )}

                <div>
                    <div className="text-xs font-semibold uppercase tracking-wide text-gray-500">Status</div>
                    {booking.status === 'cancelled' ? (
                        <div className="mt-2"><StatusBadge status="cancelled" />{booking.cancelled_by && <span className="ml-2 text-xs text-gray-500">by {booking.cancelled_by}</span>}</div>
                    ) : (
                        <div className="mt-2 flex items-center gap-2">
                            {steps.map((step, index) => (
                                <div key={step} className="flex items-center gap-2">
                                    <span className={`rounded-full px-2.5 py-0.5 text-xs font-medium ${
                                        index <= reached ? STATUS_STYLE[step] : 'bg-white text-gray-400 ring-1 ring-gray-200'
                                    }`}>
                                        {STATUS_LABEL[step]}
                                    </span>
                                    {index < steps.length - 1 && <span className="text-gray-300">›</span>}
                                </div>
                            ))}
                        </div>
                    )}
                </div>

                {open ? (
                    <div className="space-y-4 border-t border-gray-200 pt-4">
                        <div>
                            <label className="mb-1 block font-medium text-gray-700" htmlFor="call_time">Call time (Dhaka)</label>
                            <input
                                id="call_time"
                                type="datetime-local"
                                value={form.data.call_time}
                                onChange={(event) => form.setData('call_time', event.target.value)}
                                className="w-full rounded-md border-gray-300 text-sm"
                            />
                            {form.errors.call_time && <p className="mt-1 text-xs text-red-600">{form.errors.call_time}</p>}
                        </div>
                        <div>
                            <label className="mb-1 block font-medium text-gray-700" htmlFor="admin_note">Admin note</label>
                            <textarea
                                id="admin_note"
                                rows={3}
                                value={form.data.admin_note}
                                onChange={(event) => form.setData('admin_note', event.target.value)}
                                className="w-full rounded-md border-gray-300 text-sm"
                                placeholder="Internal notes about this call"
                            />
                        </div>
                        <div>
                            <label className="mb-1 block font-medium text-gray-700" htmlFor="handled_by">Handled by</label>
                            <input
                                id="handled_by"
                                value={form.data.handled_by}
                                onChange={(event) => form.setData('handled_by', event.target.value)}
                                className="w-full rounded-md border-gray-300 text-sm"
                            />
                        </div>
                    </div>
                ) : (
                    <div className="space-y-2 border-t border-gray-200 pt-4 text-gray-700">
                        {booking.scheduled_at && <div>Call time: {dateTime(booking.scheduled_at)}</div>}
                        {booking.handled_by && <div>Handled by: {booking.handled_by}</div>}
                        {booking.admin_note && <div className="whitespace-pre-line">Note: {booking.admin_note}</div>}
                    </div>
                )}

                <div className="border-t border-gray-200 pt-4">
                    <div className="text-xs font-semibold uppercase tracking-wide text-gray-500">Activity</div>
                    <ul className="mt-2 space-y-1 text-gray-600">
                        <li>• Requested {ago(booking.created_at)} from the app</li>
                        {booking.updated_at && booking.updated_at !== booking.created_at && (
                            <li>• Last updated {ago(booking.updated_at)}</li>
                        )}
                    </ul>
                </div>
            </div>
        </SlideOver>
    );
}
