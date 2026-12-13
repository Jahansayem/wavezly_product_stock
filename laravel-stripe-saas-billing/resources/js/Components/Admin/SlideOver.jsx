import { useEffect } from 'react';

/**
 * Right-hand panel over a dimmed backdrop. Closes on Escape or a click on
 * the backdrop.
 */
export default function SlideOver({ open, title, onClose, children, footer }) {
    useEffect(() => {
        if (!open) return undefined;
        const onKey = (event) => event.key === 'Escape' && onClose();
        window.addEventListener('keydown', onKey);
        return () => window.removeEventListener('keydown', onKey);
    }, [open, onClose]);

    if (!open) return null;

    return (
        <div className="fixed inset-0 z-40 flex justify-end" role="dialog" aria-modal="true" aria-label={title}>
            <div className="absolute inset-0 bg-gray-900/40" onClick={onClose} />
            <div className="relative flex h-full w-full max-w-md flex-col bg-white shadow-xl">
                <div className="flex h-16 items-center justify-between border-b border-gray-200 px-5">
                    <h2 className="text-base font-semibold text-gray-900">{title}</h2>
                    <button
                        type="button"
                        onClick={onClose}
                        className="rounded-md p-2 text-gray-400 hover:bg-gray-100 hover:text-gray-600"
                        aria-label="Close"
                    >
                        <svg className="h-5 w-5" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                            <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M6 18L18 6M6 6l12 12" />
                        </svg>
                    </button>
                </div>
                <div className="flex-1 overflow-y-auto px-5 py-4">{children}</div>
                {footer && <div className="border-t border-gray-200 px-5 py-3">{footer}</div>}
            </div>
        </div>
    );
}
