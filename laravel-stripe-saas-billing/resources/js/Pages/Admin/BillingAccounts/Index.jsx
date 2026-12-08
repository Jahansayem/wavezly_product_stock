import AlertBanner from '@/Components/Admin/AlertBanner';
import Badge, { getStatusVariant } from '@/Components/Admin/Badge';
import AdminLayout from '@/Layouts/AdminLayout';
import { Head, Link, router, useForm } from '@inertiajs/react';
import { useState } from 'react';

export default function Index({ accounts, filters, statuses, supabaseAdmin }) {
    const [search, setSearch] = useState(filters.search || '');
    const [status, setStatus] = useState(filters.status || '');
    const syncForm = useForm({});

    const applyFilters = () => {
        router.get(route('admin.billing-accounts.index'), {
            search: search || undefined,
            status: status || undefined,
        }, {
            preserveState: true,
            replace: true,
        });
    };

    return (
        <AdminLayout header="Billing Accounts">
            <Head title="Billing Accounts" />

            {!supabaseAdmin.configured && (
                <div className="mb-6">
                    <AlertBanner variant="warning" title="Supabase admin integration is not configured">
                        Add {supabaseAdmin.missing.join(' and ')} to the Laravel billing app `.env` file, then restart the server before syncing owners.
                    </AlertBanner>
                </div>
            )}

            <div className="mb-6 flex flex-col gap-3 rounded-lg bg-white p-4 shadow sm:flex-row sm:items-end sm:justify-between">
                <div className="grid flex-1 gap-3 sm:grid-cols-3">
                    <div>
                        <label className="mb-1 block text-sm font-medium text-gray-700">Search</label>
                        <input
                            value={search}
                            onChange={(event) => setSearch(event.target.value)}
                            onKeyDown={(event) => event.key === 'Enter' && applyFilters()}
                            className="w-full rounded-md border border-gray-300 px-3 py-2 text-sm"
                            placeholder="Owner, shop, phone, Supabase ID"
                        />
                    </div>
                    <div>
                        <label className="mb-1 block text-sm font-medium text-gray-700">Status</label>
                        <select
                            value={status}
                            onChange={(event) => setStatus(event.target.value)}
                            className="w-full rounded-md border border-gray-300 px-3 py-2 text-sm"
                        >
                            <option value="">All statuses</option>
                            {statuses.map((item) => (
                                <option key={item} value={item}>{item}</option>
                            ))}
                        </select>
                    </div>
                    <div className="flex items-end gap-2">
                        <button
                            type="button"
                            onClick={applyFilters}
                            className="rounded-md bg-indigo-600 px-4 py-2 text-sm font-medium text-white"
                        >
                            Filter
                        </button>
                        <Link
                            href={route('admin.billing-accounts.index')}
                            className="rounded-md bg-gray-100 px-4 py-2 text-sm font-medium text-gray-700"
                        >
                            Reset
                        </Link>
                    </div>
                </div>
                <button
                    type="button"
                    onClick={() => syncForm.post(route('admin.billing-accounts.sync-owners'))}
                    className="rounded-md bg-emerald-600 px-4 py-2 text-sm font-medium text-white"
                    disabled={syncForm.processing}
                >
                    {syncForm.processing ? 'Syncing...' : 'Sync Owners From Supabase'}
                </button>
            </div>

            <div className="overflow-hidden rounded-lg bg-white shadow">
                <table className="min-w-full divide-y divide-gray-200">
                    <thead className="bg-gray-50">
                        <tr>
                            <th className="px-4 py-3 text-left text-xs font-semibold uppercase tracking-wide text-gray-500">Owner</th>
                            <th className="px-4 py-3 text-left text-xs font-semibold uppercase tracking-wide text-gray-500">Shop</th>
                            <th className="px-4 py-3 text-left text-xs font-semibold uppercase tracking-wide text-gray-500">Plan</th>
                            <th className="px-4 py-3 text-left text-xs font-semibold uppercase tracking-wide text-gray-500">Status</th>
                            <th className="px-4 py-3 text-left text-xs font-semibold uppercase tracking-wide text-gray-500">Read-only</th>
                            <th className="px-4 py-3 text-left text-xs font-semibold uppercase tracking-wide text-gray-500">Staff</th>
                            <th className="px-4 py-3 text-left text-xs font-semibold uppercase tracking-wide text-gray-500">Last Sync</th>
                        </tr>
                    </thead>
                    <tbody className="divide-y divide-gray-200 bg-white">
                        {accounts.data.map((account) => (
                            <tr key={account.id}>
                                <td className="px-4 py-4 text-sm">
                                    <Link href={route('admin.billing-accounts.show', account.id)} className="font-medium text-indigo-600">
                                        {account.owner_name}
                                    </Link>
                                    <div className="text-xs text-gray-500">{account.phone || account.supabase_user_id}</div>
                                </td>
                                <td className="px-4 py-4 text-sm text-gray-700">{account.shop_name || 'No shop name'}</td>
                                <td className="px-4 py-4 text-sm text-gray-700">{account.current_plan?.name || 'No plan'}</td>
                                <td className="px-4 py-4 text-sm">
                                    <Badge variant={getStatusVariant(account.status)}>{account.status}</Badge>
                                </td>
                                <td className="px-4 py-4 text-sm text-gray-700">{account.read_only ? 'Yes' : 'No'}</td>
                                <td className="px-4 py-4 text-sm text-gray-700">{account.staff_count}</td>
                                <td className="px-4 py-4 text-sm text-gray-700">{account.last_synced_at ? new Date(account.last_synced_at).toLocaleString() : 'Never'}</td>
                            </tr>
                        ))}
                    </tbody>
                </table>
            </div>
        </AdminLayout>
    );
}
