import { chromium } from 'playwright';
import fs from 'node:fs';
import path from 'node:path';

const baseUrl = process.env.PERF_BASE_URL || 'http://localhost:3100';
const outputDir = path.resolve('artifacts/phase2-review');
const viewports = [
  { name: '1366x768', width: 1366, height: 768 },
  { name: '1080p', width: 1920, height: 1080 },
  { name: '4k', width: 3840, height: 2160 },
];

fs.mkdirSync(outputDir, { recursive: true });
const browser = await chromium.launch({ headless: true });
const results = [];
try {
  for (const viewport of viewports) {
    const page = await browser.newPage({ viewport: { width: viewport.width, height: viewport.height } });
    const pageErrors = [];
    page.on('pageerror', (error) => pageErrors.push(error.message));
    page.on('console', (message) => { if (message.type() === 'error') pageErrors.push(message.text()); });
    page.on('requestfailed', (request) => {
      const failure = request.failure()?.errorText || 'unknown';
      if (failure !== 'net::ERR_ABORTED') pageErrors.push(`request failed: ${request.method()} ${request.url()} (${failure})`);
    });
    await page.goto(new URL('/display/queue', baseUrl).toString(), { waitUntil: 'domcontentloaded' });
    await page.getByRole('heading', { name: 'Called · Please proceed' }).waitFor({ timeout: 20000 });
    await page.waitForFunction(() => !document.querySelector('header')?.innerText.includes('--:--'), null, { timeout: 10000 });
    await page.waitForTimeout(250);
    const metrics = await page.evaluate(() => {
      const root = document.documentElement;
      const main = document.querySelector('main');
      const called = document.querySelector('[aria-label="Called tickets"]');
      return {
        viewportWidth: window.innerWidth,
        viewportHeight: window.innerHeight,
        documentWidth: root.scrollWidth,
        documentHeight: root.scrollHeight,
        bodyWidth: document.body.scrollWidth,
        bodyHeight: document.body.scrollHeight,
        mainPresent: Boolean(main),
        calledPanelPresent: Boolean(called),
        closedStatePresent: document.body.innerText.includes('We’ll be with you soon'),
        clockPresent: Boolean(document.body.innerText.match(/\d{1,2}:\d{2}/)),
        phoneTextVisible: /(?:\+?256|0)\d[\d\s-]{7,}/.test(document.body.innerText),
      };
    });
    await page.screenshot({ path: path.join(outputDir, `queue-${viewport.name}.png`), fullPage: true });
    const overflow = metrics.documentWidth > viewport.width || metrics.documentHeight > viewport.height;
    results.push({ viewport: viewport.name, ...metrics, pageErrors });
    console.log(JSON.stringify(results.at(-1)));
    await page.close();
    if (overflow || !metrics.mainPresent || (!metrics.calledPanelPresent && !metrics.closedStatePresent) || !metrics.clockPresent || metrics.phoneTextVisible || pageErrors.length) {
      throw new Error(`Queue display viewport check failed at ${viewport.name}`);
    }
  }
  console.log(JSON.stringify(results, null, 2));
} finally {
  await browser.close();
}
