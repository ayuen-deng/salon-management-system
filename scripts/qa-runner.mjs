import { chromium } from 'playwright';
import { getQaTargetConfig, verifyQaTarget } from './qa-target-guard.mjs';

let config;
try {
  config = getQaTargetConfig(process.env);
  await verifyQaTarget(config);
} catch (error) {
  console.error(`QA safety check stopped: ${error instanceof Error ? error.message : 'target verification failed'}`);
  process.exit(1);
}

const browser = await chromium.launch({ headless: true });
const failures = [];
const checks = [];

try {
  for (const route of [
    { path: '/desk', label: 'customer kiosk' },
    { path: '/display/queue', label: 'public queue display' },
  ]) {
    const page = await browser.newPage();
    let pageErrors = 0;
    page.on('pageerror', () => { pageErrors += 1; });

    try {
      const response = await page.goto(`${config.baseUrl}${route.path}`, {
        waitUntil: 'domcontentloaded',
        timeout: 15000,
      });
      const hasBody = await page.locator('body').evaluate((body) => body.innerText.trim().length > 0);
      const passed = Boolean(response?.ok() && hasBody && pageErrors === 0);
      checks.push({ path: route.path, label: route.label, status: response?.status() ?? 0, passed });
      if (!passed) failures.push(route.path);
    } catch {
      checks.push({ path: route.path, label: route.label, status: 0, passed: false });
      failures.push(route.path);
    } finally {
      await page.close();
    }
  }
} finally {
  await browser.close();
}

for (const check of checks) {
  console.log(`${check.passed ? 'PASS' : 'FAIL'} ${check.label} (${check.status || 'no response'})`);
}

console.log(`Read-only QA smoke: ${checks.filter((check) => check.passed).length}/${checks.length} checks passed; environment=${config.appEnv}; database=${config.projectRef}.`);
console.log('No login, customer data, or business mutations were used.');

if (failures.length) process.exitCode = 1;
