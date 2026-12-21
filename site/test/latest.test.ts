import { test } from 'node:test';
import assert from 'node:assert/strict';
import { pickLatestReleases, pickPreviousRelease } from '../src/lib/utils.ts';

function release(
  osVersion: string,
  buildNumber: string,
  releaseDate: string,
  flags: Partial<{ isBeta: boolean; isRC: boolean; isDeviceSpecific: boolean }> = {},
) {
  return { osVersion, buildNumber, releaseDate, isBeta: false, isRC: false, ...flags };
}

test('a pending higher-version beta survives a later current-series GA', () => {
  const releases = [
    release('27.0', '27A5192e', '2026-06-22', { isBeta: true }),
    release('26.6', '17F100', '2026-06-25'),
  ];
  const { ga, prerelease } = pickLatestReleases(releases);
  assert.equal(ga?.buildNumber, '17F100');
  assert.equal(prerelease?.buildNumber, '27A5192e');
});

test('a shipped GA supersedes its prereleases', () => {
  const releases = [
    release('26.0', '25A5295e', '2026-06-01', { isBeta: true }),
    release('26.0', '25A350', '2026-06-10', { isRC: true }),
    release('26.0', '25A354', '2026-06-15'),
  ];
  const { ga, prerelease } = pickLatestReleases(releases);
  assert.equal(ga?.buildNumber, '25A354');
  assert.equal(prerelease, null);
});

test('beta-only history yields no GA', () => {
  const releases = [
    release('27.0', '26A5388g', '2026-07-20', { isBeta: true }),
    release('27.0', '26A5378n', '2026-07-13', { isBeta: true }),
  ];
  const { ga, prerelease } = pickLatestReleases(releases);
  assert.equal(ga, null);
  assert.equal(prerelease?.buildNumber, '26A5388g');
});

test('empty input yields nothing', () => {
  assert.deepEqual(pickLatestReleases([]), { ga: null, prerelease: null });
});

test('a newer lower-version prerelease does not hide a pending higher-version beta', () => {
  const releases = [
    release('27.0', '26A5388g', '2026-07-20', { isBeta: true }),
    release('26.6', '25G100', '2026-07-21'),
    release('15.7', '24H500a', '2026-07-22', { isBeta: true }),
  ];
  assert.equal(pickLatestReleases(releases).prerelease?.buildNumber, '26A5388g');
});

test('the universal build is the latest stable over a newer device-specific build', () => {
  const releases = [
    release('27.2.1', '26B131', '2026-11-20'),
    release('27.2.1', '26B8132', '2026-11-24', { isDeviceSpecific: true }),
  ];
  assert.equal(pickLatestReleases(releases).ga?.buildNumber, '26B131');
});

test('a device-specific build without a universal one is still the latest stable', () => {
  const releases = [
    release('26.3.1', '25D2128', '2026-03-04'),
    release('26.3.2', '25D2140', '2026-03-10', { isDeviceSpecific: true }),
  ];
  assert.equal(pickLatestReleases(releases).ga?.buildNumber, '25D2140');
});

test('the previous release never has a higher version', () => {
  const releases = [
    release('26.6.1', '25G76', '2026-08-01'),
    release('27.0', '26A5406e', '2026-08-10', { isBeta: true }),
    release('26.6.2', '25G83', '2026-08-12'),
    release('27.0', '26A5425a', '2026-08-24', { isBeta: true }),
  ];
  assert.equal(pickPreviousRelease(releases[2], releases)?.buildNumber, '25G76');
  assert.equal(pickPreviousRelease(releases[3], releases)?.buildNumber, '26A5406e');
});

test('the first beta of a version follows the highest version before it', () => {
  const releases = [
    release('26.6', '25G5028f', '2026-06-01', { isBeta: true }),
    release('26.5.1', '25F80', '2026-06-05'),
    release('27.0', '26A5353q', '2026-06-08', { isBeta: true }),
  ];
  assert.equal(pickPreviousRelease(releases[2], releases)?.buildNumber, '25G5028f');
});

test('the previous release prefers a universal build of the same maturity', () => {
  const releases = [
    release('27.2', '26B120', '2026-11-01', { isRC: true }),
    release('27.2', '26B8125', '2026-11-05', { isDeviceSpecific: true }),
    release('27.2.1', '26B131', '2026-11-20'),
  ];
  assert.equal(pickPreviousRelease(releases[2], releases)?.buildNumber, '26B8125');
  releases.push(release('27.2', '26B123', '2026-11-04'));
  assert.equal(pickPreviousRelease(releases[2], releases)?.buildNumber, '26B123');
});

test('the oldest release has no previous release', () => {
  const only = release('11.0', '20A5343i', '2020-07-22', { isBeta: true });
  assert.equal(pickPreviousRelease(only, [only]), null);
});
