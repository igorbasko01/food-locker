// @ts-check
const { defineConfig, devices } = require('@playwright/test');

const port = Number(process.env.E2E_PORT || 8765);
const baseURL = process.env.E2E_BASE_URL || `http://127.0.0.1:${port}/`;
// Optional local override, e.g. a pre-installed Chromium whose build differs
// from the one this @playwright/test version expects.
const executablePath = process.env.E2E_CHROMIUM_PATH || undefined;

module.exports = defineConfig({
  testDir: './tests',
  timeout: 120_000,
  expect: { timeout: 10_000 },
  fullyParallel: false,
  workers: 1,
  forbidOnly: !!process.env.CI,
  retries: process.env.CI ? 1 : 0,
  reporter: process.env.CI
    ? [['list'], ['html', { open: 'never' }]]
    : [['list']],
  use: {
    baseURL,
    headless: true,
    viewport: { width: 412, height: 915 },
    trace: 'retain-on-failure',
    screenshot: 'only-on-failure',
  },
  projects: [
    {
      name: 'chromium',
      use: {
        ...devices['Desktop Chrome'],
        viewport: { width: 412, height: 915 },
        launchOptions: executablePath ? { executablePath } : {},
      },
    },
  ],
  // Skipped when E2E_BASE_URL points at an already running server.
  webServer: process.env.E2E_BASE_URL
    ? undefined
    : {
        command: `python3 -m http.server ${port} --bind 127.0.0.1 --directory ../build/web`,
        url: baseURL,
        reuseExistingServer: !process.env.CI,
        timeout: 30_000,
        stdout: 'ignore',
      },
});
