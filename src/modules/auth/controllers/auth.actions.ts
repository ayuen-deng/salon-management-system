'use server';

import { AuthRepository, UserSession } from '../models/auth.repository';
import { Result } from '@/shared/models/result';
import { changeOwnPinSchema, signInSchema } from '../models/login.schema';
import { redirect } from 'next/navigation';

class AuthController {
  private repo = new AuthRepository();

  async login(username: string, pin: string, next?: string | null): Promise<Result<{ redirectTo: string }>> {
    return this.repo.signInWithCredentials(username, pin, next);
  }

  async logout(): Promise<Result<void>> {
    return this.repo.signOut();
  }
}

export async function signInAction(formData: FormData): Promise<Result<{ redirectTo: string }>> {
  const parsed = signInSchema.safeParse({
    username: formData.get('username'),
    pin: formData.get('pin'),
  });
  if (!parsed.success) return { success: false, error: { code: 'VALIDATION_ERROR', message: 'Enter a valid username and six-digit PIN.' } };

  const controller = new AuthController();
  return controller.login(parsed.data.username, parsed.data.pin, String(formData.get('next') || '') || null);
}

export async function logoutAction(): Promise<void> {
  const controller = new AuthController();
  await controller.logout();
  redirect('/login');
}

export async function getCurrentUserAction(): Promise<UserSession | null> {
  const repo = new AuthRepository();
  return repo.getCurrentUser();
}

export async function changeTemporaryPinAction(pin: string, confirmation: string, next?: string): Promise<Result<{ redirectUrl: string }>> {
  const repo = new AuthRepository();
  return repo.changeTemporaryPin(pin, confirmation, next);
}

export async function changeOwnPinAction(formData: FormData): Promise<Result<{ redirectUrl: string }>> {
  const parsed = changeOwnPinSchema.safeParse({
    currentPin: formData.get('currentPin'),
    pin: formData.get('pin'),
    confirmation: formData.get('confirmation'),
  });
  if (!parsed.success) return { success: false, error: { code: 'VALIDATION_ERROR', message: 'Enter your current PIN and matching six-digit new PIN.' } };
  const repo = new AuthRepository();
  return repo.changeOwnPin(parsed.data.currentPin, parsed.data.pin);
}
