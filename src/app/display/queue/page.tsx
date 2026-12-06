import { QueueDisplayView } from '@/modules/queue';
import { getQueueDisplayBoardAction } from '@/modules/visits/controllers/visit.actions';
import { getBusinessDayStatusAction } from '@/modules/reception/controllers/reception.actions';
import type { QueueDisplayBoardState } from '@/modules/visits';

const EMPTY_BOARD: QueueDisplayBoardState = {
  called: [],
  nowServing: [],
  nextUp: [],
  waitingList: [],
  estimatedWaitMinutes: 0,
  instructionText: 'Please pay at reception, then watch this screen for your turn.',
};

export const metadata = {
  title: 'Queue Display | Mzuri Unisex Salon',
};

export const dynamic = 'force-dynamic';

export default async function QueueDisplayPage() {
  const [boardResult, dayResult] = await Promise.all([
    getQueueDisplayBoardAction(),
    getBusinessDayStatusAction(),
  ]);

  return (
    <main className="min-h-screen bg-slate-950">
      <QueueDisplayView
        board={boardResult.success ? boardResult.data : EMPTY_BOARD}
        boardLoaded={boardResult.success}
        businessDayOpen={dayResult.success ? dayResult.data.is_open : true}
        timestamp={new Date().toISOString()}
      />
    </main>
  );
}
