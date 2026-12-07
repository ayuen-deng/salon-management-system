export interface QueueAnnouncement {
  ticketCode: string;
  assignedTo?: string;
}

const DIGITS: Record<string, string> = {
  '0': 'zero', '1': 'one', '2': 'two', '3': 'three', '4': 'four',
  '5': 'five', '6': 'six', '7': 'seven', '8': 'eight', '9': 'nine',
};

export function formatQueueAnnouncement(item: QueueAnnouncement) {
  const code = [...item.ticketCode].map((character) => DIGITS[character] || character.toUpperCase()).join(', ');
  return `Ticket ${code}, please proceed to ${item.assignedTo || 'the next station'}.`;
}

/** Processes each queued call only after the previous speech has completed. */
export async function drainQueueAnnouncements(
  queue: QueueAnnouncement[],
  announce: (item: QueueAnnouncement) => Promise<void>,
  shouldContinue: () => boolean,
  intervalMs = 0,
) {
  while (queue.length > 0 && shouldContinue()) {
    const item = queue.shift();
    if (!item) break;
    await announce(item);
    if (queue.length > 0 && shouldContinue() && intervalMs > 0) {
      await new Promise((resolve) => setTimeout(resolve, intervalMs));
    }
  }
}
