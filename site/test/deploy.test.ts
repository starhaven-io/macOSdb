import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { loadConfig, prepareBuildOutput } from '../scripts/deploy.mjs';

const trusted = {
  worker: {
    name: 'macosdb',
    compatibilityDate: '2026-04-01',
    workersDev: false,
    env: { ASSETS: { type: 'assets' } },
  },
};

function fixture() {
  const output = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'macosdb-deploy-test-')), 'output');
  const worker = path.join(output, 'v1', 'workers', 'default');
  fs.mkdirSync(path.join(worker, 'bundle', 'chunks'), { recursive: true });
  fs.mkdirSync(path.join(worker, 'assets'), { recursive: true });
  fs.writeFileSync(path.join(worker, 'bundle', 'entry.mjs'), 'export default {};\n');
  fs.writeFileSync(path.join(worker, 'assets', 'index.html'), '<!doctype html>\n');
  fs.writeFileSync(
    path.join(worker, 'worker.config.json'),
    JSON.stringify({
      name: 'other',
      workersDev: true,
      domains: ['example.com'],
      env: { DB: { type: 'd1', id: 'x' } },
      manifest: { type: 'partial', mainModule: 'chunks/evil.mjs', modules: {} },
    }),
  );
  fs.writeFileSync(
    path.join(output, 'v1', 'config.json'),
    JSON.stringify({ settings: { accountId: 'other' }, buildContext: { isPreview: true, mode: 'production' } }),
  );
  return output;
}

const read = (file: string) => JSON.parse(fs.readFileSync(file, 'utf8'));

test('prepareBuildOutput replaces generated config with the trusted config', () => {
  const output = fixture();
  prepareBuildOutput(output, trusted);
  assert.deepEqual(read(path.join(output, 'v1', 'workers', 'default', 'worker.config.json')), {
    ...trusted.worker,
    manifest: { type: 'partial', mainModule: 'entry.mjs', modules: {} },
  });
  assert.deepEqual(read(path.join(output, 'v1', 'config.json')), {
    buildContext: { isPreview: false, mode: 'production' },
  });
});

test('prepareBuildOutput rejects symlinks anywhere in the build output', () => {
  for (const link of [
    ['bundle', 'chunks', 'environ.mjs'],
    ['assets', 'leak.txt'],
  ]) {
    const output = fixture();
    fs.symlinkSync('/proc/self/environ', path.join(output, 'v1', 'workers', 'default', ...link));
    assert.throws(() => prepareBuildOutput(output, trusted), /non-regular build output/);
  }
});

test('prepareBuildOutput rejects Workers, containers and files it would not deploy', () => {
  for (const extra of [
    ['v1', 'workers', 'prerender'],
    ['v1', 'containers'],
    ['v1', 'workers', 'default', 'extra'],
  ]) {
    const output = fixture();
    fs.mkdirSync(path.join(output, ...extra));
    assert.throws(() => prepareBuildOutput(output, trusted), /Unexpected build output/);
  }
});

test('prepareBuildOutput requires the bundle entry', () => {
  const output = fixture();
  fs.rmSync(path.join(output, 'v1', 'workers', 'default', 'bundle', 'entry.mjs'));
  assert.throws(() => prepareBuildOutput(output, trusted));
});

test('the Worker is reachable only through its out-of-band custom domain', async () => {
  const { worker } = await loadConfig();
  assert.equal(worker.workersDev, false);
  assert.equal(worker.previewUrls, false);
  assert.equal(Object.hasOwn(worker, 'domains'), false);
});
