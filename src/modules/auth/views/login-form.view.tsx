'use client';

import React, { useRef, useState } from 'react';
import { useRouter, useSearchParams } from 'next/navigation';
import { Eye, EyeOff } from 'lucide-react';
import Image from 'next/image';
import { signInAction } from '../controllers/auth.actions';
import { validateSignInCredentials } from '../controllers/login.controller';

export function LoginFormView() {
  const router = useRouter();
  const searchParams = useSearchParams();
  const [username, setUsername] = useState('');
  const [pin, setPin] = useState('');
  const [showPin, setShowPin] = useState(false);
  const [pending, setPending] = useState(false);
  const [error, setError] = useState('');
  const errorRef = useRef<HTMLDivElement>(null);
  const submitting = useRef(false);

  async function handleSubmit(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (submitting.current) return;
    const parsed = validateSignInCredentials({ username, pin });
    if (!parsed.success) {
      setError(parsed.error.issues[0]?.message || 'Check your username and PIN.');
      requestAnimationFrame(() => errorRef.current?.focus());
      return;
    }

    submitting.current = true;
    setPending(true);
    setError('');
    const formData = new FormData();
    formData.set('username', parsed.data.username);
    formData.set('pin', parsed.data.pin);
    const next = searchParams.get('next');
    if (next) formData.set('next', next);

    try {
      const result = await signInAction(formData);
      if (!result.success) {
        setError(result.error.message);
        requestAnimationFrame(() => errorRef.current?.focus());
        return;
      }
      router.replace(result.data.redirectTo);
      router.refresh();
    } catch {
      setError('Sign-in could not be completed. Check your connection and try again.');
      requestAnimationFrame(() => errorRef.current?.focus());
    } finally {
      submitting.current = false;
      setPending(false);
    }
  }

  return (
    <div className="min-h-screen w-full flex flex-col lg:flex-row bg-[#F6F8FB] text-[#0A0E14] font-sans">
      <div className="relative w-full lg:w-1/2 min-h-[240px] lg:min-h-screen bg-[#0A0E14] flex flex-col justify-between p-6 md:p-12 overflow-hidden">
        <div className="absolute inset-0 z-0 pointer-events-none">
          <Image src="/images/salon_hero.jpg" alt="Mzuri Unisex Salon Interior" fill priority className="object-cover object-center opacity-30 scale-105 pointer-events-none" />
          <div className="absolute inset-0 bg-gradient-to-t from-[#0A0E14] via-[#0A0E14]/80 to-[#1F4FD8]/40 pointer-events-none" />
        </div>
        <div className="relative z-10">
          <div className="text-sm font-medium text-[#7B9BF0] mb-1">Mbarara</div>
          <h1 className="text-2xl md:text-4xl tracking-tight text-white font-semibold"><span>Mzuri </span><span className="font-normal text-slate-200">Unisex Salon</span></h1>
        </div>
        <div className="relative z-10 hidden lg:block space-y-2 max-w-md">
          <p className="text-slate-200 text-sm leading-relaxed font-normal">Sign in to your workspace.</p>
        </div>
      </div>

      <div className="w-full lg:w-1/2 flex items-center justify-center p-6 md:p-12">
        <div className="w-full max-w-md bg-white border border-[#E2E7EF] rounded-2xl p-6 md:p-8 shadow-xs space-y-6">
          <div className="space-y-1">
            <h2 className="text-xl font-semibold tracking-tight text-[#0A0E14]">Sign in</h2>
            <p className="text-xs text-[#566174]">Enter your username and PIN to access your workspace.</p>
          </div>

          <form onSubmit={handleSubmit} aria-busy={pending} className="space-y-4">
            {error && <div ref={errorRef} tabIndex={-1} aria-live="polite" aria-atomic="true" className="p-3 text-xs bg-rose-50 border border-rose-200 text-[#B42318] rounded-xl font-medium text-center">{error}</div>}
            <div className="space-y-1.5">
              <label htmlFor="login-username" className="text-xs font-semibold text-[#0A0E14] block">Username</label>
              <input id="login-username" name="username" type="text" required autoComplete="username" autoCapitalize="none" autoCorrect="off" spellCheck={false} value={username} onChange={(event) => setUsername(event.target.value)} placeholder="Enter username" className="w-full min-h-11 text-sm px-3.5 py-2.5 bg-white border border-[#E2E7EF] rounded-xl text-[#0A0E14] outline-none focus:ring-2 focus:ring-[#7B9BF0] focus:border-[#1F4FD8] transition-all" />
            </div>

            <div className="space-y-1.5">
              <label htmlFor="login-pin" className="text-xs font-semibold text-[#0A0E14] block">PIN</label>
              <div className="relative">
                <input id="login-pin" name="pin" type={showPin ? 'text' : 'password'} required inputMode="numeric" autoComplete="current-password" pattern="[0-9]{6}" minLength={6} maxLength={6} value={pin} onChange={(event) => setPin(event.target.value.replace(/\D/g, '').slice(0, 6))} placeholder="Six-digit PIN" className="w-full min-h-11 text-sm px-3.5 py-2.5 pr-12 bg-white border border-[#E2E7EF] rounded-xl text-[#0A0E14] outline-none focus:ring-2 focus:ring-[#7B9BF0] focus:border-[#1F4FD8] tracking-[0.25em]" />
                <button type="button" aria-label={showPin ? 'Hide PIN' : 'Show PIN'} aria-pressed={showPin} onClick={() => setShowPin((value) => !value)} className="absolute right-3 top-1/2 -translate-y-1/2 min-h-11 min-w-9 grid place-items-center text-slate-500 hover:text-slate-800">
                  {showPin ? <EyeOff className="w-4 h-4" aria-hidden="true" /> : <Eye className="w-4 h-4" aria-hidden="true" />}
                </button>
              </div>
            </div>

            <button type="submit" disabled={pending} className="w-full min-h-11 mt-2 rounded-xl bg-[#1F4FD8] hover:bg-[#1A43B8] active:scale-[0.99] text-white font-semibold text-sm transition-all shadow-xs disabled:opacity-70 disabled:cursor-wait">
              {pending ? 'Signing in…' : 'Sign in'}
            </button>
          </form>

          <p className="text-center text-xs text-[#566174]">Forgot your PIN? Ask the manager or HR to reset it.</p>
          <div className="pt-3 border-t border-[#E2E7EF] text-center text-[11px] text-[#566174]">
            Customer tablet and queue screen are paired salon devices and do not use this sign-in.
          </div>
        </div>
      </div>
    </div>
  );
}
