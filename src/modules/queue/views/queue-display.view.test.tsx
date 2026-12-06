import React from 'react';
import { renderToStaticMarkup } from 'react-dom/server';
import { describe, expect, it, vi } from 'vitest';
vi.mock('./queue-display-live.client', () => ({ QueueDisplayLiveRefresh: () => null }));
import { QueueDisplayView } from './queue-display.view';

describe('QueueDisplayView server snapshot', () => {
  it('renders initial queue tickets with the board marked ready', () => {
    const markup = renderToStaticMarkup(
      <QueueDisplayView
        businessDayOpen={true}
        boardLoaded={true}
        timestamp="2026-12-05T08:00:00Z"
        board={{
          called: [{ ticketCode: 'T42', status: 'called', assignedTo: 'Grace', queuedAt: '2026-12-05T08:00:00Z' }],
          nowServing: [],
          nextUp: [],
          waitingList: [],
          estimatedWaitMinutes: 0,
          instructionText: 'Please proceed to reception.',
        }}
      />,
    );

    expect(markup).toContain('data-board-ready="true"');
    expect(markup).toContain('T42');
    expect(markup).toContain('Grace');
  });
});
