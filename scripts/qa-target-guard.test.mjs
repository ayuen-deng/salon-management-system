import assert from 'node:assert/strict';
import test from 'node:test';
import { APPROVED_STAGING_PROJECT_REF, getQaTargetConfig, verifyQaTarget } from './qa-target-guard.mjs';

const stagingEnv = {
  APP_ENV: 'staging',
  TESTDAY_BASE_URL: 'https://staging.example.test',
  TESTDAY_SUPABASE_URL: `https://${APPROVED_STAGING_PROJECT_REF}.supabase.co`,
  TESTDAY_ALLOWED_SUPABASE_REF: APPROVED_STAGING_PROJECT_REF,
};

test('rejects missing or production app environments', () => {
  assert.throws(() => getQaTargetConfig({}), /APP_ENV/);
  assert.throws(() => getQaTargetConfig({ ...stagingEnv, APP_ENV: 'production' }), /Production is never allowed/);
});

test('accepts only the approved staging database ref', () => {
  assert.equal(getQaTargetConfig(stagingEnv).projectRef, APPROVED_STAGING_PROJECT_REF);
  assert.throws(() => getQaTargetConfig({
    ...stagingEnv,
    TESTDAY_SUPABASE_URL: 'https://akwxbwhbaeckwmiwsxcf.supabase.co',
    TESTDAY_ALLOWED_SUPABASE_REF: 'akwxbwhbaeckwmiwsxcf',
  }), /approved staging Supabase project ref/);
});

test('local runs require localhost and local Supabase', () => {
  assert.equal(getQaTargetConfig({
    APP_ENV: 'local', TESTDAY_BASE_URL: 'http://127.0.0.1:3000',
    TESTDAY_SUPABASE_URL: 'http://127.0.0.1:54321', TESTDAY_ALLOWED_SUPABASE_REF: 'local',
  }).projectRef, 'local');
  assert.throws(() => getQaTargetConfig({
    APP_ENV: 'local', TESTDAY_BASE_URL: 'https://staging.example.test',
    TESTDAY_SUPABASE_URL: 'https://aaaaaaaaaaaaaaaaaaaa.supabase.co', TESTDAY_ALLOWED_SUPABASE_REF: 'local',
  }), /Local runs require/);
});

test('rejects credential-bearing or non-HTTPS remote URLs', () => {
  assert.throws(() => getQaTargetConfig({ ...stagingEnv, TESTDAY_BASE_URL: 'https://user:password@staging.example.test' }), /valid HTTPS URL/);
  assert.throws(() => getQaTargetConfig({ ...stagingEnv, TESTDAY_BASE_URL: 'http://staging.example.test' }), /valid HTTPS URL/);
});

test('requires server attestation to match app and database target', async () => {
  const config = getQaTargetConfig(stagingEnv);
  await assert.rejects(
    verifyQaTarget(config, async () => ({ ok: true, json: async () => ({ appEnv: 'production', projectRef: config.projectRef }) })),
    /targets do not match/,
  );
  await assert.rejects(verifyQaTarget(config, async () => ({ ok: false })), /non-production test target attestation/);
  assert.deepEqual(
    await verifyQaTarget(config, async () => ({ ok: true, json: async () => ({ appEnv: config.appEnv, projectRef: config.projectRef }) })),
    { appEnv: config.appEnv, projectRef: config.projectRef },
  );
});
