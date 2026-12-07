import React from 'react';
import type { QueueDisplayBoardState, QueueDisplayBoardItem } from '@/modules/visits';
import { QueueDisplayClock } from './queue-display-clock.client';
import { QueueDisplayClientControls } from './queue-display-controls.client';
import { QueueDisplayLiveRefresh } from './queue-display-live.client';

function TicketCode({ item, prominent = false }: { item: QueueDisplayBoardItem; prominent?: boolean }) {
  return <span className={`tabular-nums font-black tracking-wide ${prominent ? 'text-[clamp(2.8rem,7vw,8.5rem)]' : 'text-[clamp(1.2rem,2vw,3rem)]'}`}>{item.ticketCode}</span>;
}

export function QueueDisplayView({
  board,
  boardLoaded,
  businessDayOpen,
  timestamp,
}: {
  board: QueueDisplayBoardState;
  boardLoaded: boolean;
  businessDayOpen: boolean;
  timestamp: string;
}) {
  const salonName = process.env.NEXT_PUBLIC_SALON_NAME || 'Mzuri Unisex Salon';
  const branchName = process.env.NEXT_PUBLIC_BRANCH_NAME || 'Mbarara';
  const waitingVisible = board.waitingList.slice(0, 8);
  const moreWaiting = Math.max(0, board.waitingList.length - waitingVisible.length);

  return (
    <div data-board-ready={boardLoaded ? 'true' : 'false'} className="h-dvh min-h-[620px] overflow-hidden bg-[#F3F6FC] px-[clamp(12px,2vw,40px)] py-[clamp(10px,1.5vh,24px)] text-[#0B1427] font-sans select-none">
      <QueueDisplayLiveRefresh />
      <div className="mx-auto flex h-full max-w-[2600px] flex-col gap-[clamp(10px,1.5vh,22px)]">
        <header className="flex min-h-[64px] shrink-0 items-center justify-between border-b border-slate-200 pb-3">
          <div className="flex min-w-0 items-center gap-3">
            <div className="grid h-12 w-12 shrink-0 place-items-center rounded-2xl bg-[#1749D1] text-2xl font-black text-white shadow-sm" aria-label={`${salonName} logo`}>M</div>
            <div className="min-w-0"><h1 className="truncate text-[clamp(1rem,1.8vw,2rem)] font-bold tracking-tight">{salonName}</h1><p className="text-sm font-medium text-slate-500">{branchName}</p></div>
          </div>
          <div className="flex items-center gap-[clamp(10px,2vw,36px)] text-right">
            <QueueDisplayClock timestamp={timestamp} />
            <QueueDisplayClientControls called={board.called} />
          </div>
        </header>

        {businessDayOpen ? (
          <main className="grid min-h-0 flex-1 grid-rows-[1.08fr_.92fr] gap-[clamp(10px,1.5vh,22px)]">
            <div className="grid min-h-0 grid-cols-[1.65fr_1fr] gap-[clamp(10px,1.5vw,24px)]">
              <section aria-label="Called tickets" className="flex min-h-0 flex-col overflow-hidden rounded-[clamp(18px,2.5vw,40px)] border border-blue-200 bg-white shadow-sm">
                <div className="flex shrink-0 items-center justify-between border-b border-blue-100 px-[clamp(16px,2vw,36px)] py-[clamp(12px,1.6vh,24px)]"><div><p className="text-xs font-bold tracking-[.18em] text-[#1749D1]">Please proceed</p><h2 className="text-[clamp(1.25rem,2vw,2.4rem)] font-extrabold">Called · Please proceed</h2></div><span className="rounded-full bg-blue-50 px-4 py-1.5 text-sm font-bold text-[#1749D1]">{board.called.length} called</span></div>
                <div className="grid min-h-0 flex-1 grid-cols-2 gap-[clamp(10px,1vw,18px)] p-[clamp(12px,1.5vw,28px)]">
                  {board.called.length === 0 ? <div className="col-span-2 flex items-center justify-center rounded-3xl bg-[#F5F8FF] text-center"><div><div className="text-[clamp(2rem,5vw,5rem)] font-black text-slate-300">—</div><p className="mt-2 text-[clamp(.9rem,1.4vw,1.4rem)] font-semibold text-slate-500">Please watch the screen for your ticket</p></div></div> : board.called.slice(0, 4).map((item) => <article key={item.ticketCode} className="queue-call-pulse flex min-h-0 flex-col items-center justify-center rounded-[clamp(16px,2vw,32px)] bg-[#1749D1] px-3 text-center text-white shadow-md"><p className="text-[clamp(.7rem,1.2vw,1.4rem)] font-bold tracking-[.2em] text-blue-100">Called · Please proceed</p><TicketCode item={item} prominent /><p className="text-[clamp(1rem,2vw,2rem)] font-bold">{item.assignedTo || 'Please proceed to reception'}</p></article>)}
                </div>
              </section>

              <section aria-label="Being served now" className="flex min-h-0 flex-col overflow-hidden rounded-[clamp(18px,2.5vw,40px)] border border-slate-200 bg-white shadow-sm">
                <div className="flex shrink-0 items-center justify-between border-b border-slate-100 px-[clamp(16px,2vw,36px)] py-[clamp(12px,1.6vh,24px)]"><div><p className="text-xs font-bold tracking-[.18em] text-slate-500">At a station</p><h2 className="text-[clamp(1.25rem,2vw,2.4rem)] font-extrabold">Being served now</h2></div><span className="rounded-full bg-slate-100 px-4 py-1.5 text-sm font-bold text-slate-700">{board.nowServing.length} serving</span></div>
                <div className="flex min-h-0 flex-1 flex-col gap-3 overflow-hidden p-[clamp(12px,1.5vw,28px)]">
                  {board.nowServing.length === 0 ? <div className="flex flex-1 items-center justify-center rounded-3xl bg-slate-50 text-center text-[clamp(.9rem,1.5vw,1.5rem)] font-medium text-slate-500">No one is being served right now.</div> : board.nowServing.slice(0, 3).map((item) => <article key={item.ticketCode} className="flex min-h-0 flex-1 items-center justify-between gap-3 rounded-3xl bg-[#F4F6FA] px-[clamp(12px,1.4vw,28px)]"><TicketCode item={item} /><div className="text-right"><p className="text-xs font-semibold tracking-wide text-slate-500">Stylist</p><p className="text-[clamp(1rem,1.8vw,2rem)] font-bold">{item.assignedTo}</p></div></article>)}
                </div>
              </section>
            </div>

            <div className="grid min-h-0 grid-cols-[.82fr_1.15fr_1fr] gap-[clamp(10px,1.5vw,24px)]">
              <section aria-label="Queue counts" className="grid min-h-0 grid-cols-1 gap-2 rounded-[clamp(18px,2.5vw,40px)] border border-slate-200 bg-white p-[clamp(12px,1.4vw,26px)] shadow-sm">{[['Waiting', board.waitingList.length], ['Up next', board.nextUp.length], ['Serving now', board.nowServing.length]].map(([label, count]) => <div key={label} className="flex min-h-0 items-center justify-between border-b border-slate-100 last:border-0"><span className="text-[clamp(.8rem,1.2vw,1.3rem)] font-semibold text-slate-500">{label}</span><span className="tabular-nums text-[clamp(1.4rem,2.5vw,3rem)] font-black text-[#1749D1]">{count}</span></div>)}</section>
              <section aria-label="Up next" className="min-h-0 overflow-hidden rounded-[clamp(18px,2.5vw,40px)] border border-slate-200 bg-white p-[clamp(12px,1.4vw,26px)] shadow-sm"><div className="mb-2 flex items-center justify-between"><h2 className="text-[clamp(1rem,1.5vw,1.7rem)] font-extrabold">Up next</h2><span className="text-xs font-semibold text-slate-500">Next three</span></div>{board.nextUp.length === 0 ? <div className="flex h-[75%] items-center justify-center text-center text-sm text-slate-500">Next tickets will appear here.</div> : <div className="grid h-[calc(100%-2rem)] grid-rows-3 gap-2">{board.nextUp.map((item) => <div key={item.ticketCode} className="flex min-h-0 items-center justify-between gap-3 rounded-2xl bg-[#F4F6FA] px-4"><TicketCode item={item} /><span className="truncate text-right text-[clamp(.75rem,1vw,1.1rem)] font-semibold text-slate-600">{item.nextDetail || `For ${item.assignedTo}`}</span></div>)}</div>}</section>
              <section aria-label="Waiting tickets" className="min-h-0 overflow-hidden rounded-[clamp(18px,2.5vw,40px)] border border-slate-200 bg-white p-[clamp(12px,1.4vw,26px)] shadow-sm"><div className="mb-2 flex items-center justify-between"><h2 className="text-[clamp(1rem,1.5vw,1.7rem)] font-extrabold">Waiting</h2><span className="text-xs font-semibold text-slate-500">In queue</span></div>{board.waitingList.length === 0 ? <div className="flex h-[75%] items-center justify-center text-center text-sm text-slate-500">No one is waiting.</div> : <><div className="grid grid-cols-4 gap-2">{waitingVisible.map((item) => <div key={item.ticketCode} className="rounded-xl bg-[#F4F6FA] py-2 text-center"><TicketCode item={item} /></div>)}</div>{moreWaiting > 0 && <p className="mt-2 text-center text-sm font-semibold text-slate-500">+ {moreWaiting} more</p>}</>}</section>
            </div>
          </main>
        ) : (
          <main className="flex min-h-0 flex-1 items-center justify-center rounded-[clamp(20px,3vw,48px)] border border-slate-200 bg-white text-center shadow-sm"><div><div className="mx-auto grid h-20 w-20 place-items-center rounded-full bg-blue-50 text-4xl text-[#1749D1]">M</div><h2 className="mt-5 text-[clamp(2rem,5vw,5rem)] font-black">We’ll be with you soon</h2><p className="mt-3 text-[clamp(1rem,2vw,1.8rem)] text-slate-500">The salon is currently closed.</p></div></main>
        )}

        <footer className="flex min-h-9 shrink-0 items-center justify-between gap-3 border-t border-slate-200 pt-2 text-[clamp(.65rem,.9vw,.95rem)] text-slate-500"><p className="truncate">{board.instructionText}</p><p className="shrink-0">Pair this screen to enable announcements</p></footer>
      </div>
    </div>
  );
}
