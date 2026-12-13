// Date/time helpers for the training-call pages. Every value is shown in
// Asia/Dhaka, whatever the admin's own browser time zone is.

export const TIMEZONE = 'Asia/Dhaka';

/** "15:00" / "15:00:00" → "3:00 PM". */
export function clock(time) {
    if (!time) return '';
    const [h, m] = time.split(':').map(Number);
    const h12 = h % 12 === 0 ? 12 : h % 12;
    return `${h12}:${String(m).padStart(2, '0')} ${h < 12 ? 'AM' : 'PM'}`;
}

/** "10:00", "12:00" → "10:00 AM – 12:00 PM". */
export function windowLabel(start, end) {
    return `${clock(start)} – ${clock(end)}`;
}

/** "2026-12-15" → "Tue, 15 Dec". */
export function dayLabel(date) {
    if (!date) return '';
    const d = new Date(`${date}T00:00:00Z`);
    return d.toLocaleDateString('en-GB', { weekday: 'short', day: 'numeric', month: 'short', timeZone: 'UTC' });
}

/** Today in Dhaka as "2026-12-13". */
export function todayKey() {
    return new Intl.DateTimeFormat('en-CA', { timeZone: TIMEZONE }).format(new Date());
}

/** Whole days from today (Dhaka) to `date`. */
export function daysFromToday(date) {
    const a = Date.parse(`${todayKey()}T00:00:00Z`);
    const b = Date.parse(`${date}T00:00:00Z`);
    return Math.round((b - a) / 86400000);
}

/** "today", "tomorrow", "in 3 days", "yesterday", "2 days ago". */
export function relativeDay(date) {
    const n = daysFromToday(date);
    if (n === 0) return 'today';
    if (n === 1) return 'tomorrow';
    if (n === -1) return 'yesterday';
    return n > 0 ? `in ${n} days` : `${-n} days ago`;
}

/** ISO timestamp → "45m ago", "2h ago", "3d ago". */
export function ago(iso) {
    if (!iso) return '';
    const minutes = Math.max(0, Math.round((Date.now() - Date.parse(iso)) / 60000));
    if (minutes < 1) return 'just now';
    if (minutes < 60) return `${minutes}m ago`;
    const hours = Math.round(minutes / 60);
    if (hours < 24) return `${hours}h ago`;
    return `${Math.round(hours / 24)}d ago`;
}

/** ISO timestamp → "13 Dec, 11:30 AM" in Dhaka. */
export function dateTime(iso) {
    if (!iso) return '';
    return new Date(iso).toLocaleString('en-GB', {
        timeZone: TIMEZONE,
        day: 'numeric',
        month: 'short',
        hour: 'numeric',
        minute: '2-digit',
        hour12: true,
    });
}
