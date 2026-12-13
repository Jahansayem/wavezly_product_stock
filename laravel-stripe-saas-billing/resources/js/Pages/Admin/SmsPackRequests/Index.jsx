import AlertBanner from '@/Components/Admin/AlertBanner';
import Badge from '@/Components/Admin/Badge';
import AdminLayout from '@/Layouts/AdminLayout';
import { Head, router } from '@inertiajs/react';
import { useState } from 'react';

const statusVariant = {
    pending: 'warning',
    approved: 'success',
    rejected: 'danger',
};

export default function Index({ requests, filters, statuses, loadError, supabaseAdmin }) {
    const [busyId, setBusyId] = useState(null);

    const setStatus = (status) => {
        router.get(route('admin.sms-pack-requests.index'), { status: status || 'all' }, {
            preserveState: true,
            replace: true,
        });
    };

    const approve = (request) => {
        if (!window.confirm(`Approve ${request.sms_count} SMS for ${request.shop_name || request.owner_name || request.owner_id}? Check transaction ${request.transaction_id} first.`)) {
            return;
        }
        setBusyId(request.id);
        router.post(route('admin.sms-pack-requests.approve', request.id), {}, {
            preserveScroll: true,
            onFinish: () => setBusyId(null),
        });
    };

    const reject = (request) => {
        const note = window.prompt('Reason for rejecting (optional):', '');
        if (note === null) {
            return;
        }
        setBusyId(request.id);
        router.post(route('admin.sms-pack-requests.reject', request.id), { note }, {
            preserveScroll: true,
            onFinish: () => setBusyId(null),
        });
    };

    return (
        <AdminLayout header="SMS Pack Requests">
            <Head title="SMS Pack Requests" />

            {!supabaseAdmin.configured && (
                <div className="mb-6">
                    <AlertBanner variant="warning" title="Supabase admin integration is not configured">
                        Add {supabaseAdmin.missing.join(' and ')} to the Laravel billing app `.env` file to load SMS pack requests.
                    </AlertBanner>
                </div>
            )}

            {loadError && (
                <div className="mb-6">
                    <AlertBanner variant="error">{loadError}</AlertBanner>
                </div>
            )}

            <div className="mb-6 flex flex-wrap gap-2 rounded-lg bg-white p-4 shadow">
                {[...statuses, ''].map((status) => (
                    <button
                        key={status || 'all'}
                        type="button"
                        onClick={() => setStatus(status)}
                        className={`rounded-md px-4 py-2 text-sm font-medium ${
                            filters.status === status
                                ? 'bg-indigo-600 text-white'
                                : 'bg-gray-100 text-gray-700'
                        }`}
                    >
                        {status ? status.charAt(0).toUpperCase() + status.slice(1) : 'All'}
                    </button>
                ))}
            </div>

            <div className="overflow-hidden rounded-lg bg-white shadow">
                <table className="min-w-full divide-y divide-gray-200">
                    <thead className="bg-gray-50">
                        <tr>
                            {['Shop / Owner', 'Pack', 'Amount', 'Payment', 'Submitted', 'Status', ''].map((heading) => (
                                <th key={heading} className="px-4 py-3 text-left text-xs font-semibold uppercase tracking-wide text-gray-500">
                                    {heading}
                                </th>
                            ))}
                        </tr>
                    </thead>
                    <tbody className="divide-y divide-gray-200 bg-white">
                        {requests.length === 0 && (
                            <tr>
                                <td colSpan={7} className="px-4 py-8 text-center text-sm text-gray-500">
                                    No SMS pack requests.
                                </td>
                            </tr>
                        )}
                        {requests.map((request) => (
                            <tr key={request.id}>
                                <td className="px-4 py-4 text-sm">
                                    <div className="font-medium text-gray-900">{request.shop_name || 'No shop name'}</div>
                                    <div className="text-xs text-gray-500">
                                        {request.owner_name || request.owner_id}
                                        {request.owner_phone ? ` · ${request.owner_phone}` : ''}
                                    </div>
                                </td>
                                <td className="px-4 py-4 text-sm text-gray-700">
                                    {request.pack_title_bn}
                                    <div className="text-xs text-gray-500">{request.sms_count} SMS</div>
                                </td>
                                <td className="px-4 py-4 text-sm text-gray-700">৳{Number(request.amount_bdt).toLocaleString()}</td>
                                <td className="px-4 py-4 text-sm text-gray-700">
                                    <div className="font-mono">{request.transaction_id}</div>
                                    <div className="text-xs text-gray-500">{request.channel_label || request.channel_id}</div>
                                </td>
                                <td className="px-4 py-4 text-sm text-gray-700">{new Date(request.created_at).toLocaleString()}</td>
                                <td className="px-4 py-4 text-sm">
                                    <Badge variant={statusVariant[request.status] || 'gray'}>{request.status}</Badge>
                                    {request.note && <div className="mt-1 text-xs text-gray-500">{request.note}</div>}
                                </td>
                                <td className="px-4 py-4 text-right text-sm">
                                    {request.status === 'pending' && (
                                        <div className="flex justify-end gap-2">
                                            <button
                                                type="button"
                                                disabled={busyId === request.id}
                                                onClick={() => approve(request)}
                                                className="rounded-md bg-emerald-600 px-3 py-1.5 text-xs font-medium text-white disabled:opacity-50"
                                            >
                                                Approve
                                            </button>
                                            <button
                                                type="button"
                                                disabled={busyId === request.id}
                                                onClick={() => reject(request)}
                                                className="rounded-md bg-red-50 px-3 py-1.5 text-xs font-medium text-red-700 disabled:opacity-50"
                                            >
                                                Reject
                                            </button>
                                        </div>
                                    )}
                                </td>
                            </tr>
                        ))}
                    </tbody>
                </table>
            </div>
        </AdminLayout>
    );
}
