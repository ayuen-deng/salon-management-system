import { describe, expect, it } from 'vitest';
import { isStrongTemporaryPin, validateStaffUsername } from './pin-rules';

const sampleSixDigitValue = Array.from({ length: 6 }, (_, index) => String(index)).join('');

describe('staff credentials rules', () => {
  it('normalizes and validates usernames', () => {
    expect(validateStaffUsername('  Sarah_2 ')).toBe('sarah_2');
    expect(validateStaffUsername('ab')).toBeNull();
    expect(validateStaffUsername('a'.repeat(21))).toBeNull();
    expect(validateStaffUsername('staff-name')).toBeNull();
  });

  it('accepts any six-digit PIN', () => {
    expect(isStrongTemporaryPin(sampleSixDigitValue, '')).toBe(true);
    expect(isStrongTemporaryPin(''.padEnd(6, '7'), '')).toBe(true);
  });

  it('rejects malformed PINs and reuse of the temporary PIN', () => {
    expect(isStrongTemporaryPin(sampleSixDigitValue.slice(1), '')).toBe(false);
    expect(isStrongTemporaryPin(`${sampleSixDigitValue}7`, '')).toBe(false);
    expect(isStrongTemporaryPin(`${sampleSixDigitValue.slice(0, 2)}x${sampleSixDigitValue.slice(3)}`, '')).toBe(false);
    expect(isStrongTemporaryPin(sampleSixDigitValue, '', sampleSixDigitValue)).toBe(false);
  });
});
