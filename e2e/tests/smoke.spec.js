const { test, expect } = require('@playwright/test');
const { stubWakeLock, collectErrors, enableSemantics, tab, biteCount, addWeight } = require('./helpers');

test('web app smoke: navigation, weight, bites, persistence, offline', async ({ context, page }) => {
  await stubWakeLock(context);
  const errors = collectErrors(page);

  await test.step('app loads with semantics', async () => {
    await page.goto('/');
    await enableSemantics(page);
  });

  await test.step('navigate between tabs', async () => {
    const tabs = [
      ['Weight', /Current weight|No weigh|Set height/],
      ['Bite', /Today's Bites/],
      ['Settings', /Export|Backup|Clear All Data/i],
      ['Home', /Weight Locker/],
    ];
    for (const [label, marker] of tabs) {
      await tab(page, label).click();
      await expect(page.getByText(marker).first(), `${label} tab content`).toBeVisible();
    }
  });

  await test.step('add weight 77.7', async () => {
    await addWeight(page, '77.7');
    await expect(page.getByText(/77\.7/).first()).toBeVisible();
    // The only weigh-in is the peak; the amount lost prints unsigned.
    await expect(page.getByText(/^Max lost: 0\.00 kg, from 77\.70/)).toBeVisible();
  });

  let bitesAfterTap;
  await test.step('bite counter increments', async () => {
    await tab(page, 'Bite').click();
    await expect(page.getByText("Today's Bites")).toBeVisible();
    const before = await biteCount(page);
    expect(before).not.toBeNaN();
    await page.getByRole('button', { name: /Log a bite/ }).click();
    await expect.poll(() => biteCount(page)).toBe(before + 1);
    bitesAfterTap = before + 1;
  });

  await test.step('weight and bite count persist after reload', async () => {
    await page.reload();
    await enableSemantics(page);
    await tab(page, 'Weight').click();
    await expect(page.getByText(/77\.7/).first()).toBeVisible();
    await tab(page, 'Bite').click();
    await expect(page.getByText("Today's Bites")).toBeVisible();
    await expect.poll(() => biteCount(page)).toBe(bitesAfterTap);
  });

  await test.step('service worker registered', async () => {
    const scriptURL = await page.evaluate(async () => {
      const r = await navigator.serviceWorker.getRegistration();
      const w = r && (r.active || r.waiting || r.installing);
      return w ? w.scriptURL : null;
    });
    expect(scriptURL).toBe(new URL('/service_worker.js', page.url()).href);
  });

  await test.step('no page errors or console errors', async () => {
    expect(errors).toEqual([]);
  });
});
