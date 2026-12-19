import { bindings, defineConfig } from 'cf/config';

export default defineConfig({
  worker: {
    name: 'macosdb',
    // Explicit nodejs_compat keeps the pre-migration runtime; dates from
    // 2026-08-04 enable it by default and are a separate behavior review.
    compatibilityDate: '2026-04-01',
    compatibilityFlags: ['nodejs_compat'],
    // macosdb.com is attached out-of-band, so no `domains` are declared here,
    // and without domains workers.dev would default to on.
    workersDev: false,
    previewUrls: false,
    env: {
      ASSETS: bindings.assets(),
    },
  },
});
