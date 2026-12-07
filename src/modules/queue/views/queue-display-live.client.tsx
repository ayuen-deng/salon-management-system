'use client';

import { useRouter } from 'next/navigation';
import { useEffect } from 'react';

export function QueueDisplayLiveRefresh() {
  const router = useRouter();

  useEffect(() => {
    let active = true;
    let stopQueue = () => {};
    let stopBusinessDay = () => {};
    let recoveryPoll: number | undefined;
    let refreshTimer: number | undefined;
    let idleTimer: number | undefined;
    let idleHandle: number | undefined;
    const idleWindow = window as Window & {
      requestIdleCallback?: (callback: () => void, options?: { timeout: number }) => number;
      cancelIdleCallback?: (handle: number) => void;
    };

    const refresh = () => {
      if (!active || refreshTimer !== undefined) return;
      refreshTimer = window.setTimeout(() => {
        refreshTimer = undefined;
        if (active) router.refresh();
      }, 50);
    };

    const connect = () => {
      void import('@/shared/lib/salon-live-updates').then((live) => {
        if (!active) return;
        stopQueue = live.subscribeToQueueDisplayChanges(refresh);
        stopBusinessDay = live.subscribeToKioskBusinessDayChanges(refresh);
        recoveryPoll = window.setInterval(refresh, 20000);
      });
    };

    if (idleWindow.requestIdleCallback) {
      idleHandle = idleWindow.requestIdleCallback(connect, { timeout: 2500 });
    } else {
      idleTimer = window.setTimeout(connect, 1200);
    }
    document.addEventListener('visibilitychange', refresh);

    return () => {
      active = false;
      stopQueue();
      stopBusinessDay();
      if (recoveryPoll !== undefined) window.clearInterval(recoveryPoll);
      if (refreshTimer !== undefined) window.clearTimeout(refreshTimer);
      if (idleTimer !== undefined) window.clearTimeout(idleTimer);
      if (idleHandle !== undefined) idleWindow.cancelIdleCallback?.(idleHandle);
      document.removeEventListener('visibilitychange', refresh);
    };
  }, [router]);

  return null;
}
