import { z } from 'zod';

export const signInSchema = z.object({
  username: z.string().trim().toLowerCase().regex(/^[a-z0-9._-]{3,20}$/, 'Enter a valid username.'),
  pin: z.string().regex(/^\d{6}$/, 'Enter your six-digit PIN.'),
});

export const changeOwnPinSchema = z.object({
  currentPin: z.string().regex(/^\d{6}$/),
  pin: z.string().regex(/^\d{6}$/),
  confirmation: z.string().regex(/^\d{6}$/),
}).refine((value) => value.pin === value.confirmation, { path: ['confirmation'], message: 'The PIN entries do not match.' })
  .refine((value) => value.pin !== value.currentPin, { path: ['pin'], message: 'Choose a PIN different from your current PIN.' });
