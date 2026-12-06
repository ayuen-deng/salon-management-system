'use server';

import { VisitRepository } from '../models/visit.repository';
import type {
  VisitRecord,
  QueueDisplayBoardState,
} from '../models/visit.repository';
import type { Result } from '@/shared/models/result';
import { z } from 'zod';

class VisitController {
  private repo = new VisitRepository();

  async fetchQueue(): Promise<Result<VisitRecord[]>> {
    return this.repo.getLiveQueue();
  }

  async startLine(lineId: string, reason?: string): Promise<Result<{ success: boolean }>> {
    return this.repo.startLine(lineId, reason);
  }

  async finishLine(lineId: string): Promise<Result<{ success: boolean; next_line_id?: string }>> {
    return this.repo.finishLine(lineId);
  }
}

export async function getLiveQueueAction(): Promise<Result<VisitRecord[]>> {
  const controller = new VisitController();
  return controller.fetchQueue();
}

export async function getQueueDisplayBoardAction(): Promise<Result<QueueDisplayBoardState>> {
  const repo = new VisitRepository();
  return repo.getQueueDisplayBoard();
}

export async function pairQueueDisplayAction(pairingCode: string) {
  const parsed = z.string().regex(/^\d{6}$/).safeParse(pairingCode);
  if (!parsed.success) {
    return { success: false as const, error: { code: 'VALIDATION_ERROR', message: 'Enter the six-digit pairing code.' } };
  }
  return new VisitRepository().pairQueueDisplay(pairingCode);
}

export async function verifyQueueDisplayPairingAction(sessionToken: string) {
  const parsed = z.string().regex(/^[A-Za-z0-9_-]{40,60}$/).safeParse(sessionToken);
  if (!parsed.success) {
    return { success: false as const, error: { code: 'VALIDATION_ERROR', message: 'Queue display session is invalid.' } };
  }
  return new VisitRepository().isQueueDisplayPaired(sessionToken);
}

export async function startServiceLineAction(lineId: string, reason?: string): Promise<Result<{ success: boolean }>> {
    const controller = new VisitController();
  return controller.startLine(lineId, reason);
}

export async function finishServiceLineAction(lineId: string): Promise<Result<{ success: boolean; next_line_id?: string }>> {
    const controller = new VisitController();
  return controller.finishLine(lineId);
}


