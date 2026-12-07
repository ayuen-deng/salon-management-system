import { getServiceRoleClient } from '@/shared/lib/supabase';
import { createServerSupabaseClient } from '@/shared/lib/supabase-server';
import { Result, ok, fail } from '@/shared/models/result';
import { AppRole, usernameToSyntheticEmail, getRoleHome, safeRoleRedirect } from '@/shared/models/roles';
import { getMiddlewareUserContext } from './middleware-user-context';

export interface UserSession {
  id: string;
  email: string;
  role: AppRole;
  fullName: string;
  displayName: string;
  mustChangePin: boolean;
}

export class AuthRepository {
  async changeTemporaryPin(pin: string, confirmation: string, next?: string | null): Promise<Result<{ redirectUrl: string }>> {
    const user = await this.getCurrentUser();
    if (!user) return fail({ code: 'FORBIDDEN', message: 'Sign in again to continue.' });
    if (!user.mustChangePin) return fail({ code: 'CONFLICT', message: 'No temporary PIN change is pending.' });
    const serverClient = await createServerSupabaseClient();
    const { data, error } = await serverClient.functions.invoke('change-temporary-pin', { body: { pin, confirmation } });
    if (error) {
      // FunctionsHttpError keeps the Edge Function response body in `context`.
      // Read its JSON so validation and account errors reach the user instead
      // of the generic “non-2xx status code” wrapper from supabase-js.
      let functionMessage: string | undefined;
      const context = (error as Error & { context?: unknown }).context;
      if (context instanceof Response) {
        try {
          const body = await context.clone().json() as { error?: unknown };
          if (typeof body.error === 'string') functionMessage = body.error;
        } catch {
          // Fall back to the SDK message when the function returned no JSON.
        }
      }
      return fail({ code: 'VALIDATION_ERROR', message: functionMessage || error.message || 'PIN change failed.' });
    }
    if (data?.error) return fail({ code: 'VALIDATION_ERROR', message: data.error });
    const destination = safeRoleRedirect(user.role, next) || getRoleHome(user.role);
    if (user.role !== 'owner') {
      const client = getServiceRoleClient();
      const { data: isClockedIn, error: attendanceError } = await client.rpc('is_user_clocked_in', { p_user_id: user.id });
      if (attendanceError || !isClockedIn) {
        return ok({ redirectUrl: `/attendance-gate?next=${encodeURIComponent(destination)}` });
      }
    }
    return ok({ redirectUrl: destination });
  }

  async changeOwnPin(currentPin: string, pin: string): Promise<Result<{ redirectUrl: string }>> {
    try {
      const user = await this.getCurrentUser();
      if (!user || user.mustChangePin || !user.email) return fail({ code: 'FORBIDDEN', message: 'Sign in again to change your PIN.' });
      const serverClient = await createServerSupabaseClient();
      const verified = await serverClient.auth.signInWithPassword({ email: user.email, password: currentPin });
      if (verified.error || !verified.data.user) return fail({ code: 'FORBIDDEN', message: 'Your current PIN is incorrect.' });
      const { error: updateError } = await serverClient.auth.updateUser({ password: pin });
      if (updateError) return fail({ code: 'VALIDATION_ERROR', message: 'The PIN could not be changed. Check the new PIN and retry.' });

      const admin = getServiceRoleClient();
      const { data: profile, error: profileError } = await admin
        .from('app_user')
        .select('organization_id, location_id, role, status')
        .eq('id', user.id)
        .maybeSingle();
      if (profileError || !profile || profile.status !== 'active') {
        await serverClient.auth.signOut();
        return fail({ code: 'FORBIDDEN', message: 'The PIN changed, but the account could not be verified. Contact HR.' });
      }
      const { error: auditError } = await admin.from('audit_log').insert({
        organization_id: profile.organization_id,
        location_id: profile.location_id,
        actor_id: user.id,
        actor_role: profile.role,
        action: 'PIN_CHANGED',
        entity_type: 'app_user',
        entity_id: user.id,
        category: 'access',
        reason: 'User changed own PIN',
        after: { role: profile.role },
      });
      if (auditError) {
        await serverClient.auth.signOut();
        return fail({ code: 'INTERNAL_ERROR', message: 'The PIN changed, but its audit record could not be confirmed. Contact HR.' });
      }
      return ok({ redirectUrl: getRoleHome(user.role) });
    } catch {
      return fail({ code: 'INTERNAL_ERROR', message: 'The PIN could not be changed. Retry or contact HR.' });
    }
  }

  async signInWithCredentials(username: string, pin: string, next?: string | null): Promise<Result<{ redirectTo: string }>> {
    try {
      const serverClient = await createServerSupabaseClient();
      const { data, error } = await serverClient.auth.signInWithPassword({
        email: usernameToSyntheticEmail(username),
        password: pin,
      });

      if (error || !data.user) return fail({ code: 'FORBIDDEN', message: 'Wrong username or PIN.' });

      const adminClient = getServiceRoleClient();
      const profilePromise = adminClient
        .from('app_user')
        .select('role, status, must_change_pin')
        .eq('id', data.user.id)
        .maybeSingle();
      const attendancePromise = adminClient.rpc('is_user_clocked_in', { p_user_id: data.user.id });
      const [{ data: profile, error: profileError }, { data: clockedIn, error: attendanceError }] = await Promise.all([
        profilePromise,
        attendancePromise,
      ]);

      if (profileError || !profile || profile.status !== 'active') {
        await serverClient.auth.signOut();
        return fail({ code: 'FORBIDDEN', message: 'Wrong username or PIN.' });
      }

      const role = profile.role as AppRole;
      const destination = safeRoleRedirect(role, next) || getRoleHome(role);
      const redirectTo = profile.must_change_pin
        ? `/choose-pin?next=${encodeURIComponent(destination)}`
        : role !== 'owner' && (attendanceError || !clockedIn)
          ? `/attendance-gate?next=${encodeURIComponent(destination)}`
          : destination;
      return ok({ redirectTo });
    } catch {
      return fail({ code: 'FORBIDDEN', message: 'Wrong username or PIN.' });
    }
  }

  async signOut(): Promise<Result<void>> {
    try {
      const serverClient = await createServerSupabaseClient();
      await serverClient.auth.signOut();
      return ok(undefined);
    } catch (err: unknown) {
      const message = err instanceof Error ? err.message : 'Sign out error';
      return fail({ code: 'INTERNAL_ERROR', message });
    }
  }

  async getCurrentUser(): Promise<UserSession | null> {
    try {
      const middlewareUser = await getMiddlewareUserContext();
      if (middlewareUser) return middlewareUser;

      const serverClient = await createServerSupabaseClient();
      const { data } = await serverClient.auth.getUser();
      if (!data.user) return null;
      const adminClient = getServiceRoleClient();
      const { data: profile } = await adminClient
        .from('app_user')
        .select('id, role, full_name, display_name, must_change_pin')
        .eq('id', data.user.id)
        .single();
      if (!profile) return null;
      return {
        id: profile.id,
        email: data.user.email || '',
        role: profile.role as AppRole,
        fullName: profile.full_name,
        displayName: profile.display_name,
        mustChangePin: Boolean(profile.must_change_pin),
      };
    } catch {
      return null;
    }
  }
}

export async function getAuthUser(): Promise<UserSession | null> {
  const repo = new AuthRepository();
  return repo.getCurrentUser();
}

