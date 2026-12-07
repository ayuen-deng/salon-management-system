import { expect, test } from 'playwright/test';

test('single sign-in exposes username and PIN without any role choice', async ({ page }) => {
  await page.goto('/login');

  await expect(page.getByRole('heading', { name: 'Sign in' })).toBeVisible();
  await expect(page.getByLabel('Username')).toHaveAttribute('autocomplete', 'username');
  await expect(page.getByLabel('PIN', { exact: true })).toHaveAttribute('autocomplete', 'current-password');
  await expect(page.getByLabel('PIN', { exact: true })).toHaveAttribute('inputmode', 'numeric');
  await expect(page.getByRole('button', { name: 'Sign in', exact: true })).toBeVisible();
  await expect(page.getByRole('tab')).toHaveCount(0);
  await expect(page.getByRole('button', { name: /owner|manager|reception|staff/i })).toHaveCount(0);
  await expect(page.getByText('Forgot your PIN? Ask the manager or HR to reset it.')).toBeVisible();
  await expect(page.getByText('Customer tablet and queue screen are paired salon devices and do not use this sign-in.')).toBeVisible();
});

test('phone layout keeps the PIN keypad hint and announces invalid input', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto('/login');

  const pin = page.getByLabel('PIN', { exact: true });
  await expect(pin).toBeVisible();
  await expect(pin).toHaveAttribute('inputmode', 'numeric');
  await page.getByLabel('Username').fill('test-user');
  await pin.fill('123');
  await page.getByRole('button', { name: 'Sign in', exact: true }).click();
  await expect(pin).toBeFocused();
});

test('pending state is visible while the sign-in action is in flight', async ({ page }) => {
  let releaseRequest!: () => void;
  const requestHeld = new Promise<void>((resolve) => { releaseRequest = resolve; });
  let markRequestSeen!: () => void;
  const requestSeen = new Promise<void>((resolve) => { markRequestSeen = resolve; });

  await page.route('**/login', async (route) => {
    if (route.request().method() !== 'POST') return route.continue();
    markRequestSeen();
    await requestHeld;
    await route.abort();
  });
  await page.goto('/login');
  await page.getByLabel('Username').fill('test-user');
  await page.getByLabel('PIN', { exact: true }).fill('123456');
  await page.getByRole('button', { name: 'Sign in', exact: true }).click();
  await requestSeen;
  await expect(page.getByRole('button', { name: 'Signing in…' })).toBeDisabled();
  releaseRequest();
});
