/**
 * Screenshot generator for the Play Store listing (NOT a regression test).
 *
 * Tagged `@screenshots` so it is EXCLUDED from regression slices and only runs
 * when explicitly selected — it needs a separately-running sim server, so a bare
 * `npx playwright test` should not pick it up. Serve the sim build on :6780
 * first (see docs/E2E_REGRESSION.md), then:
 *   npx playwright test --grep @screenshots --workers=1
 *
 * Output: e2e/screenshots/<theme>-*.png (gitignored). Each screen is an isolated
 * test so one failure doesn't block the rest.
 *
 * deviceScaleFactor:2 intentionally DEVIATES from playwright.config.ts's "DPR 1"
 * rule: that rule exists because a 2.6× CanvasKit render blows the regression
 * suite's 10s actionTimeout. This generator is not a regression spec — it uses a
 * 180s per-test timeout and DPR 2 gives crisp 824x1830 store captures while
 * keeping the phone (412 logical) layout. Do not "fix" it back to DPR 1.
 */

import { test, expect, Browser, Page } from '@playwright/test';

const BASE_URL = 'http://localhost:6780';
const OUT = 'screenshots';
const DPR = 2;

const phone = (theme: 'light' | 'dark') => ({
  viewport: { width: 412, height: 915 },
  deviceScaleFactor: DPR,
  locale: 'en-US',
  colorScheme: theme,
});

const sim = (page: Page, call: string) =>
  page.evaluate(`window.dartlodgeSim.${call}`);

/** Points scored by one dart in the segment format ('T20', 'D16', 'SB', 'MISS'). */
const segmentValue = (seg: string): number => {
  if (seg === 'MISS') return 0;
  if (seg === 'SB') return 25;
  if (seg === 'DB') return 50;
  const mult = seg[0] === 'T' ? 3 : seg[0] === 'D' ? 2 : 1;
  const base = Number(mult === 1 ? seg : seg.slice(1));
  if (!Number.isInteger(base) || base < 1 || base > 20) {
    throw new Error(`segmentValue: unparseable segment '${seg}'`);
  }
  return mult * base;
};

async function boot(browser: Browser, theme: 'light' | 'dark'): Promise<Page> {
  const context = await browser.newContext(phone(theme));
  const page = await context.newPage();
  await page.goto(BASE_URL, { waitUntil: 'domcontentloaded' });
  await page.waitForSelector('flutter-view, flt-glass-pane', { timeout: 60000 });
  await page.evaluate(() =>
    document.querySelector('flt-semantics-placeholder')
      ?.dispatchEvent(new MouseEvent('click', { bubbles: true })));
  await page.waitForFunction(
    () => !!(window as any).dartlodgeSim, { timeout: 60000 });
  await page.waitForTimeout(1500);
  return page;
}

for (const theme of ['light', 'dark'] as const) {
  test.describe(`Store screenshots — ${theme}`, { tag: '@screenshots' }, () => {
    test.describe.configure({ timeout: 180000 });

    const shot = async (page: Page, name: string) => {
      await page.waitForTimeout(800);
      await page.screenshot({ path: `${OUT}/${theme}-${name}.png` });
    };

    test('home', async ({ browser }) => {
      const page = await boot(browser, theme);
      await shot(page, '01-home');
      await page.context().close();
    });

    test('x01-board', async ({ browser }) => {
      const page = await boot(browser, theme);
      await page.getByRole('button', { name: /X01/i }).click();
      await page.getByRole('button', { name: /Select 501/i }).click();
      await page.getByRole('button', { name: 'New player', exact: true }).click();
      await page.getByRole('textbox', { name: /Player name/i }).fill('Luke');
      await page.getByRole('button', { name: /CREATE PLAYER/i }).click();
      await page.getByRole('button', { name: /START GAME/i }).click();
      await expect(page.getByRole('button', { name: 'Triple 20 20', exact: true }))
        .toBeVisible({ timeout: 15000 });
      for (let i = 0; i < 3; i++) {
        await page.getByRole('button', { name: 'Triple 20 20', exact: true }).click();
      }
      await shot(page, '02-x01-board');
      await page.context().close();
    });

    test('cricket-board (2 players)', async ({ browser }) => {
      const page = await boot(browser, theme);
      await page.getByRole('button', { name: /Cricket/i }).click();
      await page.getByRole('button', { name: /Standard/i }).first().click({ force: true });
      // Two players → both columns populate.
      await page.getByRole('button', { name: 'New player', exact: true }).click();
      await page.getByRole('textbox', { name: /Player name/i }).fill('Luke');
      await page.getByRole('button', { name: /CREATE PLAYER/i }).click();
      await page.getByRole('button', { name: 'New player', exact: true }).click();
      await page.getByRole('textbox', { name: /Player name/i }).fill('Fallon');
      await page.getByRole('button', { name: /CREATE PLAYER/i }).click();
      await page.getByRole('button', { name: /START GAME/i }).click();
      await expect(page.getByRole('button', { name: 'Triple 20 20', exact: true }))
        .toBeVisible({ timeout: 15000 });
      // P1: open 20, 19, 18.
      await page.getByRole('button', { name: 'Triple 20 20', exact: true }).click();
      await page.getByRole('button', { name: 'Triple 19 19', exact: true }).click();
      await page.getByRole('button', { name: 'Triple 18 18', exact: true }).click();
      await page.getByRole('button', { name: /NEXT PLAYER/i }).click({ force: true });
      // P2: open 20, hit 17, 16.
      await page.getByRole('button', { name: 'Triple 20 20', exact: true }).click();
      await page.getByRole('button', { name: 'Triple 17 17', exact: true }).click();
      await page.getByRole('button', { name: 'Double 16 16', exact: true }).click();
      await shot(page, '03-cricket-board');
      await page.context().close();
    });

    test('game-detail (history breakdown width #693)', async ({ browser }) => {
      const page = await boot(browser, theme);
      await sim(page, 'enableAutoScoring()');
      // Play a quick 301 double-out checkout so a completed game lands in
      // history, then open its detail page.
      await page.getByRole('button', { name: /X01/i }).click();
      await page.getByRole('button', { name: /Select 301/i }).click();
      await page.getByRole('button', { name: 'New player', exact: true }).click();
      await page.getByRole('textbox', { name: /Player name/i }).fill('Luke');
      await page.getByRole('button', { name: /CREATE PLAYER/i }).click();
      await page.getByRole('button', { name: /START GAME/i }).click();
      await expect(page.getByRole('button', { name: /Start camera/i }))
        .toBeVisible({ timeout: 15000 });
      for (const seg of ['T20', 'T20', 'T20']) await sim(page, `emit('${seg}')`);
      // Let the visit land before advancing (see playOne below).
      await expect(page.getByText('121').first()).toBeVisible({ timeout: 10000 });
      await sim(page, 'advance()');
      for (const seg of ['T20', 'T11', 'D14']) await sim(page, `emit('${seg}')`);
      await expect(page.getByRole('button', { name: /DONE/i }))
        .toBeVisible({ timeout: 15000 });
      await page.getByRole('button', { name: /DONE/i }).click({ force: true });

      // Home → Sessions (history) → first game card → detail.
      await page.evaluate(() =>
        document.querySelector('flt-semantics-placeholder')
          ?.dispatchEvent(new MouseEvent('click', { bubbles: true })));
      await page.waitForTimeout(600);
      await page.getByText(/Sessions/i).first().click({ force: true });
      await page.waitForTimeout(1000);
      await page.evaluate(() =>
        document.querySelector('flt-semantics-placeholder')
          ?.dispatchEvent(new MouseEvent('click', { bubbles: true })));
      await page.waitForTimeout(600);
      await page.getByText(/Luke/).first().click({ force: true });
      await page.waitForTimeout(1200);
      await shot(page, '07-game-detail');
      await page.context().close();
    });

    test('post-game summary + impact heatmap', async ({ browser }) => {
      const page = await boot(browser, theme);
      await sim(page, 'enableAutoScoring()');
      await page.getByRole('button', { name: /X01/i }).click();
      await page.getByRole('button', { name: /Select 301/i }).click();

      // Config sheet → LEGS TO WIN 1 → 2 → APPLY (2 legs = 12 positioned darts).
      await page.getByText(/Double Out/i).first().click({ force: true });
      await expect(page.getByText('LEGS TO WIN', { exact: true })).toBeVisible({ timeout: 10000 });
      await page.getByRole('button', { name: 'Increase legs to win' }).click({ force: true });
      // Wait for the stepper to reach 2 before APPLY: a tap that lands while the
      // sheet is still rebuilding is lost and leaves the sheet open. Decrement is
      // enabled only once legs to win > 1.
      await expect(page.getByRole('button', { name: 'Decrease legs to win' }))
        .toBeEnabled();
      await page.getByRole('button', { name: /APPLY/i }).click({ force: true });

      await page.getByRole('button', { name: 'New player', exact: true }).click();
      await page.getByRole('textbox', { name: /Player name/i }).fill('Luke');
      await page.getByRole('button', { name: /CREATE PLAYER/i }).click();
      await page.getByRole('button', { name: /START GAME/i }).click();
      await expect(page.getByRole('button', { name: /Start camera/i }))
        .toBeVisible({ timeout: 15000 });

      // Heatmap frame: origin = centre, radius 1.0 = double ring, 20 at top
      // (T20 ≈ y -0.6). Cluster around T20; checkout darts add spread.
      const t20 = (): [number, number] => [
        (Math.random() - 0.5) * 0.2,
        -0.6 + (Math.random() - 0.5) * 0.2,
      ];
      const emitPos = (seg: string, xy: [number, number]) =>
        sim(page, `emit('${seg}', ${xy[0].toFixed(3)}, ${xy[1].toFixed(3)})`);
      async function positionedCheckout301() {
        await emitPos('T20', t20());
        await emitPos('T20', t20());
        await emitPos('T20', t20());
        await expect(page.getByText('121').first()).toBeVisible({ timeout: 10000 });
        await sim(page, 'advance()');
        await emitPos('T20', t20());
        await emitPos('T11', [0.32 + Math.random() * 0.1, -0.12]);
        await emitPos('D14', [-0.5 + Math.random() * 0.1, 0.22]);
      }

      await positionedCheckout301();
      await expect(page.getByRole('button', { name: /Next Leg/i }))
        .toBeVisible({ timeout: 15000 });
      await page.getByRole('button', { name: /Next Leg/i }).click({ force: true });
      await expect(page.getByText('301').first()).toBeVisible({ timeout: 15000 });
      await positionedCheckout301();

      await expect(page.getByRole('button', { name: /DONE/i }))
        .toBeVisible({ timeout: 15000 });
      // Completing the game unlocks achievements (here first_180 + first_win),
      // shown as one self-dismissing 4s snackbar for the player. Wait it out
      // so the toast doesn't slice across the bottom of these marketing shots
      // (9s leaves margin).
      await page.waitForTimeout(9000);
      await shot(page, '04-post-game');
      await page.mouse.wheel(0, 1400);
      await page.waitForTimeout(900);
      await shot(page, '05-heatmap');
      await page.context().close();
    });
  });
}

// Statistics page — needs a populated career, so seed ~10 X01 games for one
// player via the sim, then open the per-player stats. Dark only (chosen theme).
test.describe('Store screenshots — stats page', { tag: '@screenshots' }, () => {
  test.describe.configure({ timeout: 600000 });

  test('player statistics over 10 X01 games', async ({ browser }) => {
    const page = await boot(browser, 'dark');
    await sim(page, 'enableAutoScoring()');

    // Varied 301 double-out games (turns of segments) so the career stats look
    // alive: different averages, all four score buckets, a 180, varied checkouts
    // (24→161), and one missed-double dart (checkout % < 100%). Each verified to
    // sum to 301 and finish on a double.
    const RECIPES: string[][][] = [
      [['T20', 'T20', 'T20'], ['T20', 'T11', 'D14']],                       // 180; out 121
      [['T20', 'T20', '20'], ['T20', 'T17', 'DB']],                         // out 161 (highest)
      [['T20', '20', '20'], ['T20', 'T20', '20'], ['T11', 'D14']],          // out 61
      [['20', '20', '20'], ['20', '20', '20'], ['T20', 'T20', '20'], ['9', 'D16']], // low avg; out 41
      [['T20', 'T19', '20'], ['T20', 'T20', '20'], ['MISS', 'D12']],        // missed double; out 24
    ];

    async function playOne(recipe: string[][], create: boolean) {
      await page.getByRole('button', { name: /X01/i }).click();
      await page.getByRole('button', { name: /Select 301/i }).click();
      if (create) {
        await page.getByRole('button', { name: 'New player', exact: true }).click();
        await page.getByRole('textbox', { name: /Player name/i }).fill('Luke');
        await page.getByRole('button', { name: /CREATE PLAYER/i }).click();
      }
      // For games 2-10 Luke is already in the ACTIVE LINEUP: GameSetupNotifier
      // re-seeds the lineup from the most-recently-active player on rebuild, so
      // the player we just played auto-selects. Go straight to START GAME.
      await page.getByRole('button', { name: /START GAME/i }).click();
      await expect(page.getByRole('button', { name: /Start camera/i }))
        .toBeVisible({ timeout: 15000 });
      // `emit()` resolves before its dart is applied (the sink queues it), so
      // wait for the visit's remaining score before `advance()`. Otherwise the
      // advance can run while the turn still has no dart, which makes it a
      // no-op, and the next visit's darts are dropped as a full turn.
      let remaining = 301;
      for (let t = 0; t < recipe.length; t++) {
        for (const seg of recipe[t]) await sim(page, `emit('${seg}')`);
        if (t < recipe.length - 1) {
          remaining -= recipe[t].reduce((sum, seg) => sum + segmentValue(seg), 0);
          await expect(page.getByText(String(remaining), { exact: true }).first())
            .toBeVisible({ timeout: 10000 });
          await sim(page, 'advance()');
        }
      }
      await expect(page.getByRole('button', { name: /DONE/i }))
        .toBeVisible({ timeout: 15000 });
      await page.getByRole('button', { name: /DONE/i }).click({ force: true });
      await expect(page.getByRole('button', { name: /X01/i }))
        .toBeVisible({ timeout: 15000 });
    }

    // 10 games = the 5 recipes played twice.
    for (let i = 0; i < 10; i++) {
      await playOne(RECIPES[i % RECIPES.length], i === 0);
    }

    // Re-activate the CanvasKit semantics tree (it can go stale after many
    // navigations) so getByText sees the home rows again.
    await page.evaluate(() =>
      document.querySelector('flt-semantics-placeholder')
        ?.dispatchEvent(new MouseEvent('click', { bubbles: true })));
    await page.waitForTimeout(600);

    // Open statistics from the home "STATISTICS" row (the a11y label also
    // includes "ANALYZE DATA", so match non-exact).
    await page.getByText(/STATISTICS/i).first().click({ force: true });
    await page.waitForTimeout(1200);

    // /stats is a "SELECT A PLAYER" list → re-activate semantics on this fresh
    // page (CanvasKit drops it per navigation), then open Luke's stats.
    await page.evaluate(() =>
      document.querySelector('flt-semantics-placeholder')
        ?.dispatchEvent(new MouseEvent('click', { bubbles: true })));
    await page.waitForTimeout(600);
    // The player-row a11y label combines "Luke" + "Last active: Today", so match
    // non-exact (same reason STATISTICS is matched non-exact).
    await page.getByText(/Luke/).first().click({ force: true });
    await page.waitForTimeout(1800);
    await page.screenshot({ path: 'screenshots/dark-06-stats.png' });
    await page.context().close();
  });
});
