const { test, expect } = require('@playwright/test');
const {
  stubWakeLock,
  skipTutorial,
  collectErrors,
  enableSemantics,
  tab,
  statTile,
  addWeight,
  daysAgo,
} = require('./helpers');

// en-US so typed dates and the tile's month/day read the same way.
test.use({ locale: 'en-US' });

// The tile's sub-line dates the peak with Flutter's en-US Md, e.g. "12/4".
const md = (d) => `${d.getMonth() + 1}/${d.getDate()}`;

test('weight tab: max lost tracks the all-time high', async ({ context, page }) => {
  await stubWakeLock(context);
  await skipTutorial(context);
  const errors = collectErrors(page);

  await test.step('fresh app shows the empty tile', async () => {
    await page.goto('/');
    await enableSemantics(page);
    await tab(page, 'Weight').click();
    await expect.poll(() => statTile(page, 'Max lost')).toBe('Max lost: --');
  });

  const peakDay = daysAgo(2);
  await test.step('a lower latest weigh-in shows the unsigned loss from the peak', async () => {
    await addWeight(page, '90', peakDay);
    await addWeight(page, '87.5', daysAgo(1));
    await expect
      .poll(() => statTile(page, 'Max lost'))
      .toBe(`Max lost: 2.50 kg, from 90.00 on ${md(peakDay)}`);
  });

  await test.step('a new high resets the loss and becomes the peak', async () => {
    const today = daysAgo(0);
    await addWeight(page, '91');
    await expect
      .poll(() => statTile(page, 'Max lost'))
      .toBe(`Max lost: 0.00 kg, from 91.00 on ${md(today)}`);
  });

  await test.step('no page errors or console errors', async () => {
    expect(errors).toEqual([]);
  });
});
