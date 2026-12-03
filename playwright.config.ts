import { defineConfig, devices } from '@playwright/test'

export default defineConfig({
  testDir: './tests/e2e',
  timeout: 30_000,
  use: {
    baseURL: 'http://127.0.0.1:4731',
    trace: 'retain-on-failure',
  },
  projects: [
    {
      name: 'chromium',
      use: { ...devices['Desktop Chrome'] },
      testIgnore: '**/pwa.spec.ts',
    },
    {
      name: 'pwa',
      use: {
        ...devices['Desktop Chrome'],
        baseURL: 'http://127.0.0.1:4173/hedwig/',
      },
      testMatch: '**/pwa.spec.ts',
    },
  ],
  webServer: [
    {
      command: 'pnpm dev',
      url: 'http://127.0.0.1:4731',
      reuseExistingServer: true,
    },
    {
      command:
        'pnpm build:pages && GITHUB_PAGES=true GITHUB_REPOSITORY=freddie-freeloader/hedwig pnpm exec vite preview --host 127.0.0.1 --port 4173 --strictPort',
      url: 'http://127.0.0.1:4173/hedwig/',
      reuseExistingServer: true,
      timeout: 180_000,
    },
  ],
})
