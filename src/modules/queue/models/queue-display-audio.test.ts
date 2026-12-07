import { describe, expect, it, vi } from 'vitest';
import { drainQueueAnnouncements, formatQueueAnnouncement } from './queue-display-audio';

describe('queue display announcements', () => {
  it('spells ticket letters and digits clearly and omits customer data', () => {
    expect(formatQueueAnnouncement({ ticketCode: 'T585', assignedTo: 'Grace' })).toBe(
      'Ticket T, five, eight, five, please proceed to Grace.',
    );
  });

  it('waits for each announcement before starting the next one', async () => {
    const queue = [{ ticketCode: 'A01' }, { ticketCode: 'B02' }];
    const order: string[] = [];
    let active = 0;
    let maxActive = 0;
    const announce = vi.fn(async (item: { ticketCode: string }) => {
      active += 1;
      maxActive = Math.max(maxActive, active);
      await Promise.resolve();
      order.push(item.ticketCode);
      active -= 1;
    });

    await drainQueueAnnouncements(queue, announce, () => true);

    expect(order).toEqual(['A01', 'B02']);
    expect(maxActive).toBe(1);
    expect(announce).toHaveBeenCalledTimes(2);
  });
});
