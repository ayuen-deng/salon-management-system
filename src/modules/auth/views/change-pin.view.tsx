'use client';

import { useRef, useState } from 'react';
import { useRouter } from 'next/navigation';
import { changeOwnPinAction } from '../controllers/auth.actions';

export function ChangePinView() {
  const router = useRouter();
  const [pending, setPending] = useState(false);
  const [error, setError] = useState('');
  const submitting = useRef(false);

  async function submit(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (submitting.current) return;
    submitting.current = true;
    setPending(true);
    setError('');
    try {
      const result = await changeOwnPinAction(new FormData(event.currentTarget));
      if (!result.success) {
        setError(result.error.message);
        return;
      }
      router.replace(result.data.redirectUrl);
      router.refresh();
    } catch {
      setError('The PIN could not be changed. Retry or contact HR.');
    } finally {
      submitting.current = false;
      setPending(false);
    }
  }

  return (
    <main className="min-h-screen bg-slate-50 flex items-center justify-center p-4">
      <section className="w-full max-w-md rounded-2xl border border-slate-200 bg-white p-7 shadow-sm space-y-5">
        <div>
          <p className="text-sm font-medium text-blue-700">Mzuri Unisex Salon</p>
          <h1 className="mt-2 text-2xl font-bold text-slate-950">Change your PIN</h1>
          <p className="mt-2 text-sm text-slate-600">Enter your current PIN and choose a new six-digit PIN.</p>
        </div>
        {error && <div role="alert" aria-live="polite" className="rounded-lg border border-rose-200 bg-rose-50 p-3 text-sm text-rose-800">{error}</div>}
        <form onSubmit={submit} aria-busy={pending} className="space-y-4">
          <label className="block space-y-1.5 text-sm font-medium text-slate-800">Current PIN
            <input name="currentPin" type="password" autoComplete="current-password" inputMode="numeric" pattern="[0-9]{6}" maxLength={6} minLength={6} required className="w-full rounded-lg border border-slate-300 px-3 py-2.5 text-lg tracking-[0.35em]" />
          </label>
          <label className="block space-y-1.5 text-sm font-medium text-slate-800">New PIN
            <input name="pin" type="password" autoComplete="new-password" inputMode="numeric" pattern="[0-9]{6}" maxLength={6} minLength={6} required className="w-full rounded-lg border border-slate-300 px-3 py-2.5 text-lg tracking-[0.35em]" />
          </label>
          <label className="block space-y-1.5 text-sm font-medium text-slate-800">Confirm new PIN
            <input name="confirmation" type="password" autoComplete="new-password" inputMode="numeric" pattern="[0-9]{6}" maxLength={6} minLength={6} required className="w-full rounded-lg border border-slate-300 px-3 py-2.5 text-lg tracking-[0.35em]" />
          </label>
          <button disabled={pending} className="w-full min-h-11 rounded-lg bg-blue-700 px-4 py-2.5 font-semibold text-white disabled:opacity-60">{pending ? 'Saving…' : 'Save new PIN'}</button>
        </form>
      </section>
    </main>
  );
}
