const { test, expect } = require('@playwright/test');
const { stubWakeLock, collectErrors, tab } = require('./helpers');

// The tutorial blocks Home's semantics, so the usual wait on the Home tab
// can't tell that semantics are on; the first card's Next button can.
async function enableSemanticsOnTutorial(page) {
  const placeholder = page.locator('flt-semantics-placeholder');
  await placeholder.waitFor({ state: 'attached', timeout: 60_000 });
  await placeholder.dispatchEvent('click');
  await expect(page.getByRole('button', { name: 'Next' })).toBeVisible({ timeout: 15_000 });
}

// Each card reads as one group: its title, its text, then "n of 3".
function card(page, title, position) {
  return page.getByRole('group', { name: new RegExp(`^${title}.* ${position} of 3$`) });
}

test('first-run tutorial: three cards, then never again', async ({ context, page }) => {
  await stubWakeLock(context);
  const errors = collectErrors(page);

  await page.goto('/');
  await enableSemanticsOnTutorial(page);

  await test.step('card 1 of 3 points at the weight button', async () => {
    await expect(card(page, 'Weigh in each morning', 1)).toBeVisible();
    await expect(page.getByRole('button', { name: 'Skip' })).toBeVisible();
    await expect(page.getByRole('button', { name: 'Back' })).toHaveCount(0);
  });

  await test.step('Next moves to card 2 of 3', async () => {
    await page.getByRole('button', { name: 'Next' }).click();
    await expect(card(page, 'Tap once per bite', 2)).toBeVisible();
    await expect(page.getByRole('button', { name: 'Skip' })).toBeVisible();
  });

  await test.step('card 3 of 3 has Done and no Skip', async () => {
    await page.getByRole('button', { name: 'Next' }).click();
    await expect(card(page, 'Watch your week', 3)).toBeVisible();
    await expect(page.getByRole('button', { name: 'Done' })).toBeVisible();
    await expect(page.getByRole('button', { name: 'Skip' })).toHaveCount(0);
  });

  await test.step('Back returns to card 2 of 3', async () => {
    await page.getByRole('button', { name: 'Back' }).click();
    await expect(card(page, 'Tap once per bite', 2)).toBeVisible();
    await page.getByRole('button', { name: 'Next' }).click();
    await expect(card(page, 'Watch your week', 3)).toBeVisible();
  });

  await test.step('Done closes it onto Home', async () => {
    await page.getByRole('button', { name: 'Done' }).click();
    await expect(page.getByText('Tap the button for each bite')).toBeVisible();
    await expect(tab(page, 'Home')).toBeVisible();
  });

  await test.step('a reload does not bring it back', async () => {
    await page.reload();
    const placeholder = page.locator('flt-semantics-placeholder');
    await placeholder.waitFor({ state: 'attached', timeout: 60_000 });
    await placeholder.dispatchEvent('click');
    await expect(tab(page, 'Home')).toBeVisible({ timeout: 15_000 });
    await expect(page.getByRole('button', { name: 'Next' })).toHaveCount(0);
  });

  expect(errors).toEqual([]);
});

test('first-run tutorial: Skip closes it for good', async ({ context, page }) => {
  await stubWakeLock(context);

  await page.goto('/');
  await enableSemanticsOnTutorial(page);
  await page.getByRole('button', { name: 'Skip' }).click();
  await expect(page.getByText('Tap the button for each bite')).toBeVisible();

  await page.reload();
  const placeholder = page.locator('flt-semantics-placeholder');
  await placeholder.waitFor({ state: 'attached', timeout: 60_000 });
  await placeholder.dispatchEvent('click');
  await expect(tab(page, 'Home')).toBeVisible({ timeout: 15_000 });
  await expect(page.getByRole('button', { name: 'Next' })).toHaveCount(0);
});
