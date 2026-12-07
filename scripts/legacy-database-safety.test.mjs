import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import test from 'node:test';

const root = path.resolve(import.meta.dirname, '..');
const retiredScripts = [
  'apply-open-day-migration.js',
  'audit-attendance.js',
  'audit-auth.mjs',
  'audit-categories.js',
  'audit-open-days-and-visits.js',
  'audit-schema.js',
  'audit-staff-skills.js',
  'audit-state.js',
  'audit-ticket-a01.js',
  'backfill-customer-names.js',
  'catalogue-import.mjs',
  'check-payment-cols.js',
  'check-queue-data.js',
  'check-receipts.js',
  'check-storage.js',
  'clean-categories.js',
  'debug-finish-line.mjs',
  'demo-scenario.mjs',
  'get-settings.js',
  'get-staff-users.js',
  'latency-check.mjs',
  'list-buckets.js',
  'list-services.js',
  'list-tables.js',
  'print-env.js',
  'save-metadata-fixed.js',
  'seed-5-weeks-history.mjs',
  'seed-all-staff-skills.js',
  'seed-devices.mjs',
  'seed-hr-phase2.mjs',
  'seed-phase2-data.mjs',
  'seed-receipt-settings.js',
  'seed-service-images.js',
  'simulate-board-fixed.js',
  'simulate-board.js',
  'test-open-day-rpc.js',
  'test-owner-att-query.js',
  'test-pdf.mjs',
  'test-receipt-pdf.js',
  'test-rpc.js',
  'test-setting-cols.js',
  'test-setting.js',
  'test-staff-eligibility.js',
  'test-supabase.js',
  'verify-peter-pool.js',
];

test('legacy database utilities stop before loading credentials or connecting', () => {
  for (const filename of retiredScripts) {
    const source = fs.readFileSync(path.join(root, 'scripts', filename), 'utf8').trim();
    assert.match(source, /retired-legacy-database-write\.cjs/iu, `${filename} must use the retirement guard`);
    assert.doesNotMatch(source, /SUPABASE_SERVICE_ROLE_KEY|\.env\.local|createClient\s*\(/iu, `${filename} must not load privileged credentials`);
  }
});

test('legacy UI samples do not preload customer or staff personal data', () => {
  const receptionView = fs.readFileSync(path.join(root, 'src', 'modules', 'visits', 'views', 'reception.view.tsx'), 'utf8');
  const hrView = fs.readFileSync(path.join(root, 'src', 'modules', 'people-hr', 'views', 'hr-portal.view.tsx'), 'utf8');

  assert.match(receptionView, /useState\(''\)/u, 'reception phone input must start empty');
  assert.doesNotMatch(receptionView, /0772123456|\+256772\d{6}/u, 'reception view must not embed a real-looking phone value');
  assert.match(hrView, /const staffList[^\n]*=\s*\[\]/u, 'the legacy HR view must not embed staff records');
  assert.doesNotMatch(hrView, /\+256\d{9}/u, 'the legacy HR view must not embed phone numbers');

  const seedData = fs.readFileSync(path.join(root, 'supabase', 'migrations', '20261004000004_seed_data.sql'), 'utf8');
  const mobileMoneySample = fs.readFileSync(path.join(root, 'demo', 'momo-statement.csv'), 'utf8');
  assert.doesNotMatch(seedData, /\+256\d{9}/u, 'the bootstrap fixture must not contain real-looking staff phone numbers');
  assert.doesNotMatch(mobileMoneySample, /\+256\d{9}/u, 'the sample statement must not contain real-looking customer phone numbers');
});

test('server page fallbacks use role labels instead of hardcoded identities', () => {
  const allowedFallbacks = new Set(['Owner', 'Manager', 'HR', 'Receptionist', 'Staff', 'Operational User']);
  const appRoot = path.join(root, 'src', 'app');
  const stack = [appRoot];
  const files = [];

  while (stack.length) {
    const current = stack.pop();
    for (const entry of fs.readdirSync(current, { withFileTypes: true })) {
      const resolved = path.join(current, entry.name);
      if (entry.isDirectory()) stack.push(resolved);
      else if (entry.isFile() && entry.name.endsWith('.tsx')) files.push(resolved);
    }
  }

  for (const filename of files) {
    const source = fs.readFileSync(filename, 'utf8');
    for (const match of source.matchAll(/userDisplayName="([^"]+)"/gu)) {
      assert.ok(allowedFallbacks.has(match[1]), `${path.relative(root, filename)} must use a role fallback`);
    }
  }
});
