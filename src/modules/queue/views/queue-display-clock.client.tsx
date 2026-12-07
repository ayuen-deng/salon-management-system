'use client';

import React, { useEffect, useState } from 'react';

function clockText(date: Date) {
  return new Intl.DateTimeFormat('en-UG', { timeZone: 'Africa/Kampala', hour: '2-digit', minute: '2-digit', second: '2-digit', hour12: true }).format(date);
}

function dateText(date: Date) {
  return new Intl.DateTimeFormat('en-UG', { timeZone: 'Africa/Kampala', weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' }).format(date);
}

export function QueueDisplayClock({ timestamp }: { timestamp: string }) {
  const [now, setNow] = useState(() => new Date(timestamp));
  useEffect(() => {
    const timer = window.setInterval(() => setNow(new Date()), 1000);
    return () => window.clearInterval(timer);
  }, []);

  return <div><div className="tabular-nums text-[clamp(1.1rem,2vw,2.3rem)] font-bold leading-none">{clockText(now)}</div><div className="mt-1 text-[clamp(.7rem,1vw,1rem)] text-slate-500">{dateText(now)}</div></div>;
}
