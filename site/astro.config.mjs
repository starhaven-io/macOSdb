// @ts-check
import { defineConfig, svgoOptimizer } from 'astro/config';
import cloudflare from '@astrojs/cloudflare';
import sitemap from '@astrojs/sitemap';
import pagefind from 'astro-pagefind';

// https://astro.build/config
export default defineConfig({
  site: 'https://macosdb.com',
  // The site uses no sessions; without this the adapter adds a SESSION KV binding.
  session: false,
  build: {
    inlineStylesheets: 'never',
  },
  adapter: cloudflare({
    prerenderEnvironment: 'node',
    imageService: 'passthrough',
  }),
  integrations: [
    sitemap({
      filter: (page) => !page.includes('/api/'),
      namespaces: {
        news: false,
        video: false,
        image: false,
      },
      chunks: {
        macos: (item) => {
          if (/\/macos\//.test(item.url)) return item;
        },
        xcode: (item) => {
          if (/\/xcode\//.test(item.url)) return item;
        },
      },
    }),
    pagefind(),
  ],
  prefetch: {
    prefetchAll: true,
    defaultStrategy: 'hover',
  },
  vite: {
    build: {
      assetsInlineLimit: 0,
    },
    environments: {
      client: {
        optimizeDeps: {
          exclude: ['astro'],
        },
      },
    },
  },
  experimental: {
    svgOptimizer: svgoOptimizer(),
  },
});
