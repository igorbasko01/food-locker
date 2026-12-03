const { expect } = require('@playwright/test');

// Headless Chromium denies the Screen Wake Lock API, which the Bite tab
// requests on every tap; stub it so the rejection doesn't surface as a pageerror.
async function stubWakeLock(context) {
  await context.addInitScript(() => {
    if (navigator.wakeLock) {
      navigator.wakeLock.request = async () => {
        const sentinel = new EventTarget();
        sentinel.released = false;
        sentinel.type = 'screen';
        sentinel.release = async () => {
          sentinel.released = true;
        };
        return sentinel;
      };
    }
  });
}

// Collects page errors and console.error messages for a final assertion.
function collectErrors(page) {
  const errors = [];
  page.on('pageerror', (e) => errors.push(`pageerror: ${e.message}`));
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(`console.error: ${m.text()}`);
  });
  return errors;
}

// Flutter web renders to a canvas; its semantics tree (and so every role and
// text locator) exists only after the hidden placeholder is activated.
async function enableSemantics(page) {
  const placeholder = page.locator('flt-semantics-placeholder');
  await placeholder.waitFor({ state: 'attached', timeout: 60_000 });
  await placeholder.dispatchEvent('click');
  await expect(page.getByRole('button', { name: /^Home/ })).toBeVisible({ timeout: 15_000 });
}

// Tab buttons are labelled like "Weight\nTab 2 of 4"; anchoring keeps
// "Weight" from also matching Home's "Log Weight".
function tab(page, label) {
  return page.getByRole('button', { name: new RegExp(`^${label}\\s+Tab \\d of 4`) });
}

// The leaf semantics text right after the "Today's Bites" label.
async function biteCount(page) {
  const texts = await page.locator('flt-semantics').evaluateAll((elements) =>
    elements
      .filter((e) => ![...e.children].some((c) => c.tagName === 'FLT-SEMANTICS'))
      .map((e) => (e.getAttribute('aria-label') || e.textContent || '').trim())
      .filter(Boolean),
  );
  const i = texts.indexOf("Today's Bites");
  return i >= 0 ? parseInt(texts[i + 1], 10) : NaN;
}

module.exports = { stubWakeLock, collectErrors, enableSemantics, tab, biteCount };
