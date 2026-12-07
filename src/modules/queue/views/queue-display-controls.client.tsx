'use client';

import React, { useEffect, useRef, useState, type FormEvent } from 'react';
import { pairQueueDisplayAction, verifyQueueDisplayPairingAction } from '@/modules/visits/controllers/visit.actions';
import type { QueueDisplayBoardItem } from '@/modules/visits';
import { drainQueueAnnouncements, formatQueueAnnouncement } from '../models/queue-display-audio';

const SESSION_KEY = 'mzuri-queue-display-session';

function chime() {
  const AudioContextClass = window.AudioContext || (window as Window & { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
  if (!AudioContextClass) return;
  const context = new AudioContextClass();
  const oscillator = context.createOscillator();
  const gain = context.createGain();
  oscillator.type = 'sine';
  oscillator.frequency.value = 740;
  gain.gain.setValueAtTime(0.0001, context.currentTime);
  gain.gain.exponentialRampToValueAtTime(0.12, context.currentTime + 0.025);
  gain.gain.exponentialRampToValueAtTime(0.0001, context.currentTime + 0.32);
  oscillator.connect(gain);
  gain.connect(context.destination);
  oscillator.start();
  oscillator.stop(context.currentTime + 0.34);
  window.setTimeout(() => { void context.close(); }, 500);
}

function speak(text: string) {
  return new Promise<void>((resolve) => {
    const synthesis = window.speechSynthesis;
    if (!synthesis || typeof window.SpeechSynthesisUtterance === 'undefined') return resolve();
    synthesis.cancel();
    const utterance = new SpeechSynthesisUtterance(text);
    let settled = false;
    const finish = () => { if (!settled) { settled = true; resolve(); } };
    utterance.onend = finish;
    utterance.onerror = finish;
    window.setTimeout(finish, 12000);
    synthesis.speak(utterance);
  });
}

export function QueueDisplayClientControls({ called }: { called: QueueDisplayBoardItem[] }) {
  const [pairingOpen, setPairingOpen] = useState(false);
  const [pairingCode, setPairingCode] = useState('');
  const [pairingBusy, setPairingBusy] = useState(false);
  const [pairingError, setPairingError] = useState('');
  const [paired, setPaired] = useState(false);
  const [pairingChecked, setPairingChecked] = useState(false);
  const [soundEnabled, setSoundEnabled] = useState(false);
  const calledCodesRef = useRef(new Set(called.map((item) => item.ticketCode)));
  const announcementQueueRef = useRef<QueueDisplayBoardItem[]>([]);
  const soundEnabledRef = useRef(false);
  const pairedRef = useRef(false);
  const speakingRef = useRef(false);

  useEffect(() => { soundEnabledRef.current = soundEnabled; }, [soundEnabled]);
  useEffect(() => { pairedRef.current = paired; }, [paired]);

  useEffect(() => {
    let live = true;
    const verify = async () => {
      const token = window.localStorage.getItem(SESSION_KEY);
      if (!token) { if (live) setPairingChecked(true); return; }
      const result = await verifyQueueDisplayPairingAction(token);
      if (live) {
        const valid = result.success && result.data === true;
        setPaired(valid);
        setPairingChecked(true);
        if (!valid) window.localStorage.removeItem(SESSION_KEY);
      }
    };
    void verify();
    return () => { live = false; };
  }, []);

  useEffect(() => {
    const previous = calledCodesRef.current;
    for (const item of called) if (!previous.has(item.ticketCode)) announcementQueueRef.current.push(item);
    calledCodesRef.current = new Set(called.map((item) => item.ticketCode));
  }, [called]);

  useEffect(() => {
    if (!paired || !soundEnabled || speakingRef.current || announcementQueueRef.current.length === 0) return;
    let cancelled = false;
    speakingRef.current = true;
    void drainQueueAnnouncements(
      announcementQueueRef.current,
      async (item) => { chime(); await speak(formatQueueAnnouncement(item)); },
      () => !cancelled && pairedRef.current && soundEnabledRef.current,
      900,
    ).finally(() => { speakingRef.current = false; });
    return () => { cancelled = true; window.speechSynthesis?.cancel(); };
  }, [paired, soundEnabled, called]);

  async function handlePair(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setPairingBusy(true);
    setPairingError('');
    try {
      const result = await pairQueueDisplayAction(pairingCode);
      if (!result.success) { setPairingError(result.error.message); return; }
      window.localStorage.setItem(SESSION_KEY, result.data.sessionToken);
      setPaired(true);
      setPairingOpen(false);
      setPairingCode('');
      setPairingChecked(true);
    } catch {
      setPairingError('Could not pair this display. Check the connection and try again.');
    } finally {
      setPairingBusy(false);
    }
  }

  function toggleSound() {
    if (!paired) return;
    const next = !soundEnabled;
    setSoundEnabled(next);
    soundEnabledRef.current = next;
    if (next) { chime(); void speak('Sound enabled.'); }
    else window.speechSynthesis?.cancel();
  }

  return (
    <>
      <div className="flex items-center gap-2">
        <button type="button" onClick={toggleSound} disabled={!paired} aria-label={paired ? (soundEnabled ? 'Turn sound off' : 'Turn sound on') : 'Pair display to enable sound'} className={`rounded-full border px-4 py-2 text-sm font-semibold transition ${paired ? soundEnabled ? 'border-blue-200 bg-blue-50 text-blue-800' : 'border-slate-300 bg-white text-slate-700' : 'cursor-not-allowed border-slate-200 bg-slate-100 text-slate-400'}`}>
          <span aria-hidden="true">{soundEnabled ? '●' : '◌'}</span> <span className="hidden sm:inline">{!paired ? 'Pair to enable sound' : soundEnabled ? 'Sound on' : 'Sound off'}</span>
        </button>
        {!paired && <button type="button" onClick={() => setPairingOpen(true)} className="rounded-full bg-[#1749D1] px-4 py-2 text-sm font-semibold text-white">{pairingChecked ? 'Pair display' : 'Checking…'}</button>}
      </div>
      {pairingOpen && <div role="dialog" aria-modal="true" aria-labelledby="pair-heading" className="fixed inset-0 z-50 grid place-items-center bg-slate-950/55 p-5"><form onSubmit={handlePair} className="w-full max-w-md space-y-5 rounded-3xl bg-white p-7 shadow-2xl"><div><p className="text-sm font-bold text-[#1749D1]">Mzuri Unisex Salon</p><h2 id="pair-heading" className="mt-2 text-2xl font-extrabold">Pair queue display</h2><p className="mt-2 text-sm text-slate-600">Enter the six-digit code created in Manager → Devices. Pairing is required before this screen can play announcements.</p></div>{pairingError && <p role="alert" className="rounded-xl bg-rose-50 p-3 text-sm text-rose-700">{pairingError}</p>}<label className="block text-sm font-semibold">Pairing code<input autoComplete="one-time-code" inputMode="numeric" pattern="[0-9]{6}" maxLength={6} value={pairingCode} onChange={(event) => setPairingCode(event.target.value.replace(/\D/g, '').slice(0, 6))} className="mt-2 w-full rounded-xl border border-slate-300 px-4 py-3 text-center text-2xl tracking-[.3em]" /></label><div className="flex gap-3"><button type="button" onClick={() => setPairingOpen(false)} className="flex-1 rounded-xl border border-slate-300 px-4 py-3 font-semibold">Cancel</button><button disabled={pairingBusy || pairingCode.length !== 6} className="flex-1 rounded-xl bg-[#1749D1] px-4 py-3 font-bold text-white disabled:opacity-50">{pairingBusy ? 'Pairing…' : 'Pair display'}</button></div></form></div>}
    </>
  );
}
