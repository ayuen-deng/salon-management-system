import { signInSchema } from '../models/login.schema';

export function validateSignInCredentials(input: { username: string; pin: string }) {
  return signInSchema.safeParse(input);
}
