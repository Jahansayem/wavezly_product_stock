import AlertBanner from '@/Components/Admin/AlertBanner';
import SlideOver from '@/Components/Admin/SlideOver';
import AdminLayout from '@/Layouts/AdminLayout';
import { windowLabel } from '@/Utils/trainingTime';
import { Head, Link, router, useForm } from '@inertiajs/react';
import { useState } from 'react';

// Saturday-first, as shops in Bangladesh count the week. Values are
// Postgres weekdays (0 = Sunday).
const WEEK_ORDER = [6, 0, 1, 2, 3, 4, 5];
const DAY_NAMES = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

function Toggle({ checked, onChange, label }) {
    return (
        <button
            type="button"
            role="switch"
            aria-checked={checked}
            aria-label={label}
            onClick={() => onChange(!checked)}
            className={`relative inline-flex h-5 w-9 shrink-0 items-center rounded-full transition ${
                checked ? 'bg-indigo-600' : 'bg-gray-300'
            }`}
        >
            <span className={`inline-block h-4 w-4 rounded-full bg-white shadow transition ${checked ? 'translate-x-4' : 'translate-x-0.5'}`} />
        </button>
    );
}

function freeTone(free, capacity) {
    if (free <= 0) return 'bg-red-100 text-red-700';
    if (free < capacity / 2 || free === 1) return 'bg-amber-100 text-amber-800';
    return 'bg-green-100 text-green-700';
}

export default function Index({ weekdays, slots, nextDays, weekCounts, supabaseAdmin, loadError }) {
    const [editing, setEditing] = useState(null);
    const byDay = (day) => slots.filter((slot) => Number(slot.weekday) === day);
    const windows = [...new Map(
        nextDays.flatMap((day) => day.windows).map((w) => [`${w.start_time}-${w.end_time}`, w]),
    ).values()].sort((a, b) => a.start_time.localeCompare(b.start_time));

    const toggle = (slot, active) => router.post(
        route('admin.training-slots.toggle', slot.id),
        { is_active: active },
        { preserveScroll: true },
    );

    return (
        <AdminLayout header="Call Slots">
            <Head title="Call Slots" />

            {!supabaseAdmin.configured && (
                <div className="mb-6">
                    <AlertBanner variant="warning" title="Supabase admin integration is not configured">
                        Add {supabaseAdmin.missing.join(' and ')} to the Laravel app `.env` file, then restart the server.
                    </AlertBanner>
                </div>
            )}
            {loadError && (
                <div className="mb-6">
                    <AlertBanner variant="error" title="Could not load call slots">{loadError}</AlertBanner>
                </div>
            )}

            <div className="mb-4 flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
                <p className="text-sm text-gray-600">
                    Times shown in the app when shops book a training call (Asia/Dhaka).{' '}
                    <Link href={route('admin.training-calls.index')} className="font-medium text-indigo-600 hover:underline">
                        View bookings
                    </Link>
                </p>
                <button
                    type="button"
                    onClick={() => setEditing({})}
                    className="rounded-md bg-indigo-600 px-4 py-2 text-sm font-medium text-white hover:bg-indigo-700"
                >
                    + Add slot
                </button>
            </div>

            <div className="mb-6 overflow-x-auto rounded-lg bg-white p-4 shadow">
                <div className="grid min-w-[56rem] grid-cols-7 gap-3">
                    {WEEK_ORDER.map((day) => {
                        const daySlots = byDay(day);
                        return (
                            <div key={day}>
                                <div className="mb-2 flex items-baseline justify-between border-b border-gray-200 pb-2">
                                    <span className="text-sm font-semibold text-gray-900">{weekdays[day]}</span>
                                    <span className="text-xs text-gray-500">{daySlots.length} {daySlots.length === 1 ? 'slot' : 'slots'}</span>
                                </div>
                                {daySlots.length === 0 && (
                                    <div className="rounded-md border border-dashed border-gray-300 px-2 py-6 text-center text-xs text-gray-400">
                                        No slots
                                    </div>
                                )}
                                <div className="space-y-2">
                                    {daySlots.map((slot) => {
                                        const booked = weekCounts[slot.id] || 0;
                                        return (
                                            <div
                                                key={slot.id}
                                                className={`rounded-md border p-2.5 text-xs ${
                                                    slot.is_active ? 'border-gray-200 bg-white' : 'border-gray-200 bg-gray-50 text-gray-400'
                                                }`}
                                            >
                                                <div className="flex items-start justify-between gap-1">
                                                    <span className={`font-medium ${slot.is_active ? 'text-gray-900' : ''}`}>
                                                        {windowLabel(slot.start_time, slot.end_time)}
                                                    </span>
                                                    <button
                                                        type="button"
                                                        onClick={() => setEditing(slot)}
                                                        className="rounded p-0.5 text-gray-400 hover:bg-gray-100 hover:text-gray-600"
                                                        aria-label="Edit slot"
                                                    >
                                                        <svg className="h-4 w-4" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                                                            <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M15.232 5.232l3.536 3.536M9 13l6.232-6.232a2.5 2.5 0 113.536 3.536L12.536 16.536 9 17l.464-3.536z" />
                                                        </svg>
                                                    </button>
                                                </div>
                                                <div className="mt-1 text-gray-500">
                                                    {slot.capacity} calls · <span className={booked >= slot.capacity ? 'text-red-600' : 'text-indigo-600'}>{booked}/{slot.capacity} booked</span>
                                                </div>
                                                <div className="mt-2 flex items-center justify-between">
                                                    <span>{slot.is_active ? 'Active' : 'Off'}</span>
                                                    <Toggle checked={!!slot.is_active} onChange={(value) => toggle(slot, value)} label="Slot active" />
                                                </div>
                                            </div>
                                        );
                                    })}
                                </div>
                            </div>
                        );
                    })}
                </div>
            </div>

            <div className="overflow-hidden rounded-lg bg-white shadow">
                <div className="border-b border-gray-200 px-4 py-3 text-sm font-semibold text-gray-900">Next 7 days</div>
                <div className="overflow-x-auto">
                    <table className="min-w-full divide-y divide-gray-200 text-sm">
                        <thead className="bg-gray-50">
                            <tr>
                                <th className="px-4 py-2 text-left text-xs font-semibold uppercase tracking-wide text-gray-500">Date</th>
                                {windows.map((w) => (
                                    <th key={`${w.start_time}-${w.end_time}`} className="px-4 py-2 text-left text-xs font-semibold uppercase tracking-wide text-gray-500">
                                        {windowLabel(w.start_time, w.end_time)}
                                    </th>
                                ))}
                            </tr>
                        </thead>
                        <tbody className="divide-y divide-gray-200">
                            {nextDays.map((day) => (
                                <tr key={day.date}>
                                    <td className="whitespace-nowrap px-4 py-2.5 text-gray-700">{day.label}</td>
                                    {windows.map((w) => {
                                        const cell = day.windows.find((x) => x.start_time === w.start_time && x.end_time === w.end_time);
                                        if (!cell) return <td key={w.start_time} className="px-4 py-2.5 text-gray-300">–</td>;
                                        if (cell.past) return <td key={w.start_time} className="px-4 py-2.5 text-xs text-gray-400">Past</td>;
                                        const free = cell.capacity - cell.booked;
                                        return (
                                            <td key={w.start_time} className="px-4 py-2.5">
                                                <span className={`inline-flex rounded-full px-2 py-0.5 text-xs font-medium ${freeTone(free, cell.capacity)}`}>
                                                    {free <= 0 ? 'Full' : `${free} left`}
                                                </span>
                                            </td>
                                        );
                                    })}
                                </tr>
                            ))}
                        </tbody>
                    </table>
                </div>
            </div>

            {editing && <SlotForm key={editing.id || 'new'} slot={editing} onClose={() => setEditing(null)} />}
        </AdminLayout>
    );
}

function SlotForm({ slot, onClose }) {
    const isNew = !slot.id;
    const form = useForm({
        weekday: slot.weekday ?? 6,
        start_time: slot.start_time?.slice(0, 5) || '10:00',
        end_time: slot.end_time?.slice(0, 5) || '12:00',
        capacity: slot.capacity ?? 3,
        is_active: slot.is_active ?? true,
    });

    const save = () => {
        const options = { preserveScroll: true, onSuccess: onClose };
        if (isNew) form.post(route('admin.training-slots.store'), options);
        else form.put(route('admin.training-slots.update', slot.id), options);
    };

    const remove = () => {
        router.delete(route('admin.training-slots.destroy', slot.id), { preserveScroll: true, onSuccess: onClose });
    };

    return (
        <SlideOver
            open
            title={isNew ? 'Add slot' : 'Edit slot'}
            onClose={onClose}
            footer={(
                <div className="flex items-center justify-between">
                    {!isNew ? (
                        <button type="button" onClick={remove} className="text-sm font-medium text-red-600 hover:text-red-700">
                            Delete
                        </button>
                    ) : <span />}
                    <div className="flex gap-2">
                        <button type="button" onClick={onClose} className="rounded-md border border-gray-300 px-3 py-2 text-sm font-medium text-gray-700 hover:bg-gray-50">
                            Cancel
                        </button>
                        <button
                            type="button"
                            onClick={save}
                            disabled={form.processing}
                            className="rounded-md bg-indigo-600 px-3 py-2 text-sm font-medium text-white hover:bg-indigo-700 disabled:opacity-50"
                        >
                            Save slot
                        </button>
                    </div>
                </div>
            )}
        >
            <div className="space-y-4 text-sm">
                <div>
                    <label className="mb-1 block font-medium text-gray-700" htmlFor="weekday">Day</label>
                    <select
                        id="weekday"
                        value={form.data.weekday}
                        onChange={(event) => form.setData('weekday', Number(event.target.value))}
                        className="w-full rounded-md border-gray-300 text-sm"
                    >
                        {WEEK_ORDER.map((day) => <option key={day} value={day}>{DAY_NAMES[day]}</option>)}
                    </select>
                    {form.errors.weekday && <p className="mt-1 text-xs text-red-600">{form.errors.weekday}</p>}
                </div>
                <div className="grid grid-cols-2 gap-3">
                    <div>
                        <label className="mb-1 block font-medium text-gray-700" htmlFor="start_time">Start time</label>
                        <input
                            id="start_time"
                            type="time"
                            value={form.data.start_time}
                            onChange={(event) => form.setData('start_time', event.target.value)}
                            className="w-full rounded-md border-gray-300 text-sm"
                        />
                        {form.errors.start_time && <p className="mt-1 text-xs text-red-600">{form.errors.start_time}</p>}
                    </div>
                    <div>
                        <label className="mb-1 block font-medium text-gray-700" htmlFor="end_time">End time</label>
                        <input
                            id="end_time"
                            type="time"
                            value={form.data.end_time}
                            onChange={(event) => form.setData('end_time', event.target.value)}
                            className="w-full rounded-md border-gray-300 text-sm"
                        />
                        {form.errors.end_time && <p className="mt-1 text-xs text-red-600">{form.errors.end_time}</p>}
                    </div>
                </div>
                <div>
                    <label className="mb-1 block font-medium text-gray-700" htmlFor="capacity">Capacity (calls)</label>
                    <input
                        id="capacity"
                        type="number"
                        min={1}
                        max={100}
                        value={form.data.capacity}
                        onChange={(event) => form.setData('capacity', event.target.value)}
                        className="w-full rounded-md border-gray-300 text-sm"
                    />
                    {form.errors.capacity && <p className="mt-1 text-xs text-red-600">{form.errors.capacity}</p>}
                </div>
                <div className="flex items-center justify-between rounded-md border border-gray-200 px-3 py-2.5">
                    <div>
                        <div className="font-medium text-gray-700">Active</div>
                        <div className="text-xs text-gray-500">Allow shops to book this slot</div>
                    </div>
                    <Toggle checked={!!form.data.is_active} onChange={(value) => form.setData('is_active', value)} label="Active" />
                </div>
                {!isNew && (
                    <p className="text-xs text-gray-500">
                        Switching a slot off or deleting it keeps the bookings already made in it.
                    </p>
                )}
            </div>
        </SlideOver>
    );
}
