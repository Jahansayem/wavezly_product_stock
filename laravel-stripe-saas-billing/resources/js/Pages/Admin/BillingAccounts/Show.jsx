import AlertBanner from '@/Components/Admin/AlertBanner';
import Badge, { getStatusVariant } from '@/Components/Admin/Badge';
import AdminLayout from '@/Layouts/AdminLayout';
import { Head, useForm } from '@inertiajs/react';

function Stat({ label, value }) {
    return (
        <div className="rounded-lg border border-gray-200 bg-white p-4">
            <div className="text-xs font-semibold uppercase tracking-wide text-gray-500">{label}</div>
            <div className="mt-1 text-sm font-medium text-gray-900">{value}</div>
        </div>
    );
}

export default function Show({ account, plans, supabaseAdmin }) {
    const trialForm = useForm({ days: 14, notes: '' });
    const activateForm = useForm({
        plan_id: account.current_plan_id || plans[0]?.id || '',
        duration_days: 30,
        support_contact: account.support_contact || '',
        notes: '',
    });
    const graceForm = useForm({ days: 7, notes: '' });
    const expireForm = useForm({ notes: '' });
    const cancelForm = useForm({ notes: '' });
    const paymentForm = useForm({
        plan_id: account.current_plan_id || '',
        amount: '',
        currency: 'BDT',
        payment_channel: 'bKash',
        reference: '',
        paid_at: '',
        notes: '',
    });
    const syncForm = useForm({});

    return (
        <AdminLayout header={account.owner_name}>
            <Head title={account.owner_name} />

            {!supabaseAdmin.configured && (
                <div className="mb-6">
                    <AlertBanner variant="warning" title="Supabase admin integration is not configured">
                        Add {supabaseAdmin.missing.join(' and ')} to the Laravel billing app `.env` file, then restart the server before using lifecycle sync actions.
                    </AlertBanner>
                </div>
            )}

            <div className="mb-6 grid gap-4 md:grid-cols-4">
                <Stat label="Status" value={<Badge variant={getStatusVariant(account.status)}>{account.status}</Badge>} />
                <Stat label="Current Plan" value={account.current_plan?.name || 'No plan'} />
                <Stat label="Read-only" value={account.read_only ? 'Enabled' : 'Disabled'} />
                <Stat label="Support Contact" value={account.support_contact || 'Not set'} />
            </div>

            <div className="grid gap-6 lg:grid-cols-[1.1fr,0.9fr]">
                <div className="space-y-6">
                    <section className="rounded-lg bg-white p-5 shadow">
                        <h2 className="mb-4 text-lg font-semibold text-gray-900">Account Details</h2>
                        <div className="grid gap-3 sm:grid-cols-2">
                            <Stat label="Supabase User ID" value={account.supabase_user_id} />
                            <Stat label="Phone" value={account.phone || 'N/A'} />
                            <Stat label="Shop Name" value={account.shop_name || 'N/A'} />
                            <Stat label="Staff Count" value={account.staff_count} />
                            <Stat label="Trial Ends" value={account.trial_ends_at || 'N/A'} />
                            <Stat label="Grace Ends" value={account.grace_ends_at || 'N/A'} />
                        </div>
                    </section>

                    <section className="rounded-lg bg-white p-5 shadow">
                        <div className="mb-4 flex items-center justify-between">
                            <h2 className="text-lg font-semibold text-gray-900">Lifecycle Actions</h2>
                            <button
                                type="button"
                                onClick={() => syncForm.post(route('admin.billing-accounts.sync-entitlement', account.id))}
                                className="rounded-md bg-indigo-600 px-3 py-2 text-sm font-medium text-white"
                            >
                                Sync Entitlement
                            </button>
                        </div>

                        <div className="grid gap-4 md:grid-cols-2">
                            <form
                                onSubmit={(event) => {
                                    event.preventDefault();
                                    trialForm.post(route('admin.billing-accounts.start-trial', account.id));
                                }}
                                className="space-y-3 rounded-lg border border-gray-200 p-4"
                            >
                                <h3 className="font-medium text-gray-900">Start Trial</h3>
                                <input value={trialForm.data.days} onChange={(e) => trialForm.setData('days', e.target.value)} className="w-full rounded-md border border-gray-300 px-3 py-2 text-sm" />
                                <textarea value={trialForm.data.notes} onChange={(e) => trialForm.setData('notes', e.target.value)} className="w-full rounded-md border border-gray-300 px-3 py-2 text-sm" rows={3} placeholder="Notes" />
                                <button className="rounded-md bg-amber-500 px-3 py-2 text-sm font-medium text-white">Start trial</button>
                            </form>

                            <form
                                onSubmit={(event) => {
                                    event.preventDefault();
                                    activateForm.post(route('admin.billing-accounts.activate', account.id));
                                }}
                                className="space-y-3 rounded-lg border border-gray-200 p-4"
                            >
                                <h3 className="font-medium text-gray-900">Activate Plan</h3>
                                <select value={activateForm.data.plan_id} onChange={(e) => activateForm.setData('plan_id', e.target.value)} className="w-full rounded-md border border-gray-300 px-3 py-2 text-sm">
                                    {plans.map((plan) => (
                                        <option key={plan.id} value={plan.id}>{plan.name}</option>
                                    ))}
                                </select>
                                <input value={activateForm.data.duration_days} onChange={(e) => activateForm.setData('duration_days', e.target.value)} className="w-full rounded-md border border-gray-300 px-3 py-2 text-sm" placeholder="Duration days" />
                                <input value={activateForm.data.support_contact} onChange={(e) => activateForm.setData('support_contact', e.target.value)} className="w-full rounded-md border border-gray-300 px-3 py-2 text-sm" placeholder="Support contact" />
                                <textarea value={activateForm.data.notes} onChange={(e) => activateForm.setData('notes', e.target.value)} className="w-full rounded-md border border-gray-300 px-3 py-2 text-sm" rows={3} placeholder="Notes" />
                                <button className="rounded-md bg-emerald-600 px-3 py-2 text-sm font-medium text-white">Activate</button>
                            </form>

                            <form
                                onSubmit={(event) => {
                                    event.preventDefault();
                                    graceForm.post(route('admin.billing-accounts.grace', account.id));
                                }}
                                className="space-y-3 rounded-lg border border-gray-200 p-4"
                            >
                                <h3 className="font-medium text-gray-900">Move To Grace</h3>
                                <input value={graceForm.data.days} onChange={(e) => graceForm.setData('days', e.target.value)} className="w-full rounded-md border border-gray-300 px-3 py-2 text-sm" />
                                <textarea value={graceForm.data.notes} onChange={(e) => graceForm.setData('notes', e.target.value)} className="w-full rounded-md border border-gray-300 px-3 py-2 text-sm" rows={3} placeholder="Notes" />
                                <button className="rounded-md bg-blue-600 px-3 py-2 text-sm font-medium text-white">Start grace</button>
                            </form>

                            <div className="space-y-4 rounded-lg border border-gray-200 p-4">
                                <form
                                    onSubmit={(event) => {
                                        event.preventDefault();
                                        expireForm.post(route('admin.billing-accounts.expire', account.id));
                                    }}
                                    className="space-y-3"
                                >
                                    <h3 className="font-medium text-gray-900">Expire Account</h3>
                                    <textarea value={expireForm.data.notes} onChange={(e) => expireForm.setData('notes', e.target.value)} className="w-full rounded-md border border-gray-300 px-3 py-2 text-sm" rows={3} placeholder="Notes" />
                                    <button className="rounded-md bg-rose-600 px-3 py-2 text-sm font-medium text-white">Expire</button>
                                </form>
                                <form
                                    onSubmit={(event) => {
                                        event.preventDefault();
                                        cancelForm.post(route('admin.billing-accounts.cancel', account.id));
                                    }}
                                    className="space-y-3"
                                >
                                    <h3 className="font-medium text-gray-900">Cancel Subscription</h3>
                                    <textarea value={cancelForm.data.notes} onChange={(e) => cancelForm.setData('notes', e.target.value)} className="w-full rounded-md border border-gray-300 px-3 py-2 text-sm" rows={3} placeholder="Notes" />
                                    <button className="rounded-md bg-gray-800 px-3 py-2 text-sm font-medium text-white">Cancel</button>
                                </form>
                            </div>
                        </div>
                    </section>

                    <section className="rounded-lg bg-white p-5 shadow">
                        <h2 className="mb-4 text-lg font-semibold text-gray-900">Manual Payments</h2>
                        <form
                            onSubmit={(event) => {
                                event.preventDefault();
                                paymentForm.post(route('admin.billing-accounts.record-payment', account.id));
                            }}
                            className="mb-6 grid gap-3 md:grid-cols-2"
                        >
                            <select value={paymentForm.data.plan_id} onChange={(e) => paymentForm.setData('plan_id', e.target.value)} className="rounded-md border border-gray-300 px-3 py-2 text-sm">
                                <option value="">No plan</option>
                                {plans.map((plan) => (
                                    <option key={plan.id} value={plan.id}>{plan.name}</option>
                                ))}
                            </select>
                            <input value={paymentForm.data.amount} onChange={(e) => paymentForm.setData('amount', e.target.value)} className="rounded-md border border-gray-300 px-3 py-2 text-sm" placeholder="Amount in minor units" />
                            <input value={paymentForm.data.currency} onChange={(e) => paymentForm.setData('currency', e.target.value)} className="rounded-md border border-gray-300 px-3 py-2 text-sm" placeholder="Currency" />
                            <input value={paymentForm.data.payment_channel} onChange={(e) => paymentForm.setData('payment_channel', e.target.value)} className="rounded-md border border-gray-300 px-3 py-2 text-sm" placeholder="Channel" />
                            <input value={paymentForm.data.reference} onChange={(e) => paymentForm.setData('reference', e.target.value)} className="rounded-md border border-gray-300 px-3 py-2 text-sm" placeholder="Reference" />
                            <input type="datetime-local" value={paymentForm.data.paid_at} onChange={(e) => paymentForm.setData('paid_at', e.target.value)} className="rounded-md border border-gray-300 px-3 py-2 text-sm" />
                            <textarea value={paymentForm.data.notes} onChange={(e) => paymentForm.setData('notes', e.target.value)} className="md:col-span-2 rounded-md border border-gray-300 px-3 py-2 text-sm" rows={3} placeholder="Payment notes" />
                            <div className="md:col-span-2">
                                <button className="rounded-md bg-indigo-600 px-3 py-2 text-sm font-medium text-white">Record payment</button>
                            </div>
                        </form>

                        <div className="space-y-3">
                            {account.manual_payments.map((payment) => (
                                <div key={payment.id} className="rounded-lg border border-gray-200 p-3 text-sm">
                                    <div className="font-medium text-gray-900">{payment.payment_channel} {payment.reference ? `• ${payment.reference}` : ''}</div>
                                    <div className="text-gray-600">{payment.amount ?? 0} {payment.currency} • {payment.status}</div>
                                </div>
                            ))}
                            {account.manual_payments.length === 0 && (
                                <div className="text-sm text-gray-500">No manual payments recorded.</div>
                            )}
                        </div>
                    </section>
                </div>

                <div className="space-y-6">
                    <section className="rounded-lg bg-white p-5 shadow">
                        <h2 className="mb-4 text-lg font-semibold text-gray-900">Subscription Timeline</h2>
                        <div className="space-y-3">
                            {account.subscriptions.map((subscription) => (
                                <div key={subscription.id} className="rounded-lg border border-gray-200 p-3">
                                    <div className="flex items-center justify-between">
                                        <div className="font-medium text-gray-900">{subscription.plan?.name || 'Trial / Manual'}</div>
                                        <Badge variant={getStatusVariant(subscription.status)}>{subscription.status}</Badge>
                                    </div>
                                    <div className="mt-1 text-sm text-gray-600">
                                        Starts: {subscription.starts_at || 'N/A'}
                                    </div>
                                    <div className="text-sm text-gray-600">
                                        Ends: {subscription.ends_at || subscription.trial_ends_at || subscription.grace_ends_at || 'N/A'}
                                    </div>
                                </div>
                            ))}
                            {account.subscriptions.length === 0 && (
                                <div className="text-sm text-gray-500">No lifecycle records yet.</div>
                            )}
                        </div>
                    </section>

                    <section className="rounded-lg bg-white p-5 shadow">
                        <h2 className="mb-4 text-lg font-semibold text-gray-900">Entitlement Sync Log</h2>
                        <div className="space-y-3">
                            {account.entitlement_sync_logs.map((log) => (
                                <div key={log.id} className="rounded-lg border border-gray-200 p-3 text-sm">
                                    <div className="flex items-center justify-between">
                                        <Badge variant={getStatusVariant(log.status)}>{log.status}</Badge>
                                        <span className="text-gray-500">{new Date(log.synced_at).toLocaleString()}</span>
                                    </div>
                                    <div className="mt-2 text-gray-700">{log.message}</div>
                                </div>
                            ))}
                            {account.entitlement_sync_logs.length === 0 && (
                                <div className="text-sm text-gray-500">No sync logs yet.</div>
                            )}
                        </div>
                    </section>
                </div>
            </div>
        </AdminLayout>
    );
}
