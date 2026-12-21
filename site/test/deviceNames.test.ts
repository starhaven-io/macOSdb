import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { deviceDisplayName, deviceNames } from '../src/lib/deviceNames.ts';

test('website device names match the Swift registry', () => {
  const swift = readFileSync(new URL('../../Sources/macOSdbCore/Models/DeviceRegistry.swift', import.meta.url), 'utf8');
  const pattern = /DeviceInfo\(model:\s*"([^"]+)",\s*chip:\s*\.\w+,\s*marketingName:\s*(?:"([^"]+)"|nil)\)/g;
  const entries = [...swift.matchAll(pattern)];

  assert.ok(entries.length > 0, 'failed to parse any DeviceRegistry entries');
  assert.equal(
    entries.length,
    swift.match(/DeviceInfo\(model:/g)?.length,
    'failed to parse every DeviceRegistry entry',
  );
  const named = entries.filter(([, , name]) => name !== undefined).map(([, model, name]) => [model, name]);
  assert.deepEqual(Object.fromEntries(named), deviceNames);
});

test('a device without a marketing name is shown by its model identifier', () => {
  assert.equal(deviceDisplayName('Mac17,8'), 'MacBook Pro (16-inch, M5 Pro, 2026)');
  assert.equal(deviceNames['Mac18,2'], undefined);
  assert.equal(deviceDisplayName('Mac18,2'), 'Mac18,2');
});
