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

// Marks the first-run Home tutorial as seen, as shared_preferences stores it
// on web, so a spec that isn't about the tutorial starts on Home itself.
async function skipTutorial(context) {
  await context.addInitScript(() => {
    localStorage.setItem('flutter.tutorial_seen', 'true');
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
// "Weight" from also matching Home's "Log weight".
function tab(page, label) {
  return page.getByRole('button', { name: new RegExp(`^${label}\\s+Tab \\d of 4`) });
}

// Every leaf semantics node's label or text, in tree order.
function semanticsTexts(page) {
  return page.locator('flt-semantics').evaluateAll((elements) =>
    elements
      .filter((e) => ![...e.children].some((c) => c.tagName === 'FLT-SEMANTICS'))
      .map((e) => (e.getAttribute('aria-label') || e.textContent || '').trim())
      .filter(Boolean),
  );
}

// Today's count, from the bite button's label: "Log a bite. 3 bites today".
async function biteCount(page) {
  const texts = await semanticsTexts(page);
  const label = texts.find((t) => t.startsWith('Log a bite.'));
  const match = label && label.match(/(\d+) bites? today/);
  return match ? parseInt(match[1], 10) : NaN;
}

// A StatTile reads as one node, "<label>: <value>[, <sub-line>]"; null if absent.
async function statTile(page, label) {
  const texts = await semanticsTexts(page);
  return texts.find((t) => t.startsWith(`${label}:`)) ?? null;
}

// Logs a weigh-in from the Weight tab's add button. A [date] is typed into the
// date picker's input mode as mm/dd/yyyy, so the page must run under en-US;
// without one the dialog keeps today.
async function addWeight(page, weight, date) {
  await tab(page, 'Weight').click();
  await page.waitForTimeout(500);
  // The add FAB has no semantic label: it's the last unlabelled button.
  const unlabelled = page.locator('flt-semantics[role=button]').filter({ hasText: /^$/ });
  if ((await unlabelled.count()) > 0) {
    await unlabelled.last().click();
  } else {
    const viewport = page.viewportSize();
    await page.mouse.click(viewport.width - 44, viewport.height - 80 - 44);
  }
  await expect(page.getByText('Log Weight').first()).toBeVisible();
  if (date) {
    // The date button is labelled with the selected date, e.g. "Sun, 12/6/2026".
    await page.getByRole('button', { name: /\d+\/\d+\/\d{4}/ }).click();
    await page.getByRole('button', { name: 'Switch to input' }).click();
    await page.getByRole('textbox', { name: /Enter Date/ }).click();
    await page.keyboard.press('ControlOrMeta+A');
    await page.keyboard.type(usDate(date));
    await page.getByRole('button', { name: 'OK' }).click();
    await expect(page.getByRole('button', { name: new RegExp(usDate(date)) })).toBeVisible();
  }
  // keyboard.type, not fill/focus: Flutter only receives keys after a real click.
  const field = page.getByRole('textbox', { name: /Weight/ });
  await field.click();
  // Right after the date picker closes, Flutter can drop the first keystroke.
  await page.waitForTimeout(300);
  await page.keyboard.type(String(weight));
  await expect(field).toHaveValue(String(weight));
  await page.getByRole('button', { name: 'Save' }).click();
  await expect(page.getByRole('button', { name: 'Save' })).toHaveCount(0);
}

// A local calendar day [daysAgo] days before today.
function daysAgo(days) {
  const d = new Date();
  d.setHours(12, 0, 0, 0);
  d.setDate(d.getDate() - days);
  return d;
}

// en-US numeric date without padding, e.g. "12/6/2026" (Flutter's yMd).
function usDate(d) {
  return `${d.getMonth() + 1}/${d.getDate()}/${d.getFullYear()}`;
}

module.exports = {
  stubWakeLock,
  skipTutorial,
  collectErrors,
  enableSemantics,
  tab,
  biteCount,
  statTile,
  addWeight,
  daysAgo,
  usDate,
};
