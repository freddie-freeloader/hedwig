import tailwindcss from '@tailwindcss/vite'
import elmPlugin from 'vite-plugin-elm'
import { VitePWA } from 'vite-plugin-pwa'
import { defineConfig } from 'vitest/config'

const pagesRepository = process.env.GITHUB_REPOSITORY?.split('/')[1]
const base =
  process.env.GITHUB_PAGES === 'true' && pagesRepository
    ? `/${pagesRepository}/`
    : '/'

// Navigation requests include the Pages prefix when this build is for GitHub Pages.
// A root preview only ever asks for `/`. The fallback itself stays `index.html`,
// which the service worker resolves next to itself, under whichever base it was served from.
const navigateFallbackAllowlist =
  base === '/'
    ? [/^\/(?:index\.html)?(?:\?.*)?$/]
    : [new RegExp(`^${base.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}(?:index\\.html)?(?:\\?.*)?$`)]

export default defineConfig({
  base,
  plugins: [
    elmPlugin(),
    tailwindcss(),
    // The service worker precaches the desk shell only. Letters and drafts stay in
    // localStorage and are not read, rewritten, or cleared when the shell updates.
    // A new worker waits until open tabs close, so a letter in progress is left alone.
    VitePWA({
      disable: Boolean(process.env.VITEST),
      registerType: 'prompt',
      injectRegister: false,
      manifest: false,
      includeAssets: [
        'favicon.svg',
        'pwa-192.png',
        'pwa-512.png',
        'pwa-maskable-512.png',
        'apple-touch-icon.png',
      ],
      workbox: {
        globPatterns: ['**/*.{js,css,html,svg,png,ico,webmanifest,woff,woff2}'],
        navigateFallback: 'index.html',
        navigateFallbackAllowlist,
        directoryIndex: 'index.html',
        cleanupOutdatedCaches: true,
        maximumFileSizeToCacheInBytes: 4 * 1024 * 1024,
      },
      devOptions: { enabled: false },
    }),
  ],
  build: {
    target: 'es2020',
  },
  server: {
    host: '0.0.0.0',
    port: 4731,
    strictPort: true,
  },
  preview: {
    host: '0.0.0.0',
    port: 4731,
    strictPort: true,
  },
  test: {
    environment: 'node',
    include: ['tests/**/*.test.ts'],
    testTimeout: 15000,
  },
})
