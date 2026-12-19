#!/usr/bin/env node
// Deploys the Build Output with configuration derived only from the checked-in
// cloudflare.config.ts. In the credential-bearing job the build output is
// untrusted: cf deploys whatever bindings, domains and routes its config files
// declare, and it uploads whatever a symlink under the tree resolves to (such
// as this process's environment) as a module or asset.
import { spawnSync } from 'node:child_process';
import { lstatSync, readdirSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const siteDir = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');

export function assertPlainTree(root) {
  const pending = [root];
  while (pending.length > 0) {
    const current = pending.pop();
    const stats = lstatSync(current);
    if (stats.isDirectory()) {
      for (const name of readdirSync(current)) pending.push(path.join(current, name));
    } else if (!stats.isFile()) {
      throw new Error(`Refusing non-regular build output: ${current}`);
    }
  }
}

function assertEntries(directory, expected) {
  const actual = readdirSync(directory).sort();
  if (actual.join('\0') !== [...expected].sort().join('\0')) {
    throw new Error(`Unexpected build output in ${directory}: ${actual.join(', ')}`);
  }
}

export async function loadConfig(site = siteDir) {
  return (await import(pathToFileURL(path.join(site, 'cloudflare.config.ts')).href)).default;
}

// The adapter always emits entry.mjs, so the bundle never chooses its own main module.
export function prepareBuildOutput(output, config) {
  const { worker, containers, ...settings } = config;
  if (containers !== undefined) throw new Error('Containers are not supported by this deploy');
  const version = path.join(output, 'v1');
  const defaultWorker = path.join(version, 'workers', 'default');
  assertPlainTree(output);
  assertEntries(output, ['v1']);
  assertEntries(version, ['config.json', 'workers']);
  assertEntries(path.join(version, 'workers'), ['default']);
  assertEntries(defaultWorker, ['assets', 'bundle', 'worker.config.json']);
  if (!lstatSync(path.join(defaultWorker, 'bundle', 'entry.mjs')).isFile()) {
    throw new Error('Build output lacks bundle/entry.mjs');
  }
  const rootConfig = {
    ...(Object.keys(settings).length > 0 ? { settings } : {}),
    buildContext: { isPreview: false, mode: 'production' },
  };
  const workerConfig = { ...worker, manifest: { type: 'partial', mainModule: 'entry.mjs', modules: {} } };
  writeFileSync(path.join(version, 'config.json'), `${JSON.stringify(rootConfig, null, 2)}\n`);
  writeFileSync(path.join(defaultWorker, 'worker.config.json'), `${JSON.stringify(workerConfig, null, 2)}\n`);
  return { rootConfig, workerConfig };
}

async function deploy(args) {
  prepareBuildOutput(path.join(siteDir, '.cloudflare', 'output'), await loadConfig());
  const cf = path.join(siteDir, 'node_modules', 'cf', 'bin', 'cf');
  // cf resolves .cloudflare/output and .env from its working directory.
  const result = spawnSync(process.execPath, [cf, 'deploy', '--prebuilt', '--no-provision', ...args], {
    cwd: siteDir,
    stdio: 'inherit',
  });
  if (result.error) throw result.error;
  return result.status ?? 1;
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  process.exitCode = await deploy(process.argv.slice(2));
}
