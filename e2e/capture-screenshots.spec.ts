/**
 * Screenshot generator for the Play Store listing and the landing page (NOT a
 * regression test).
 *
 * Tagged `@screenshots` so it is EXCLUDED from regression slices and only runs
 * when explicitly selected. Serve the sim build on :6780 first (see
 * docs/E2E_REGRESSION.md), then, from e2e/:
 *
 *   npx playwright test --grep @screenshots                      # English, dark
 *   SHOT_LANGS=en,fr,de,es,it,nl,pt npx playwright test --grep @screenshots
 *   SHOT_THEMES=dark,light npx playwright test --grep @screenshots
 *
 * Output: e2e/screenshots/raw/<lang>/<theme>-*.png (gitignored).
 * `node compose-store-images.mjs` then frames them into the store images.
 *
 * Labels are read from the ARB files, so the same steps run in every language.
 *
 * deviceScaleFactor:2 intentionally DEVIATES from playwright.config.ts's "DPR 1"
 * rule: that rule exists because a 2.6× CanvasKit render blows the regression
 * suite's 10s actionTimeout. This generator has long per-test timeouts, and
 * DPR 2 gives crisp 824x1830 captures of the phone (412 logical) layout.
 */

import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { test, expect, Browser, Page } from '@playwright/test';

const BASE_URL = 'http://localhost:6780';
const LANGS = (process.env.SHOT_LANGS ?? 'en').split(',');
const THEMES = (process.env.SHOT_THEMES ?? 'dark').split(',') as ('light' | 'dark')[];
const ARB_DIR = join(__dirname, '../lib/l10n/arb');

type Xy = [number, number];

/** Clockwise order of the segments, starting from the top of the board. */
const WIRE = [20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5];

/** Fixed seed: two runs scatter the darts the same way. */
function random(seed: number): () => number {
  let s = seed;
  return () => {
    s = (s * 1664525 + 1013904223) % 4294967296;
    return s / 4294967296;
  };
}

/**
 * Plausible impact point for a segment. Heatmap frame: origin = centre,
 * radius 1.0 = double ring, y grows downwards, 20 at the top.
 */
function impact(segment: string, rnd: () => number): Xy {
  const spread = (k: number) => (rnd() + rnd() - 1) * k;
  let radius: number;
  let degrees = 90;
  if (segment === 'MISS') radius = 1.1;
  else if (segment === 'DB') radius = 0.02;
  else if (segment === 'SB') radius = 0.07;
  else {
    const m = /^([DT]?)(\d+)$/.exec(segment);
    if (!m) throw new Error(`impact: unparseable segment '${segment}'`);
    radius = { D: 0.97, T: 0.6, '': 0.78 }[m[1] as 'D' | 'T' | ''];
    degrees = 90 - 18 * WIRE.indexOf(Number(m[2]));
  }
  const a = ((degrees + spread(14)) * Math.PI) / 180;
  radius += spread(0.1);
  return [radius * Math.cos(a), -radius * Math.sin(a)];
}

class Shooter {
  private constructor(
    readonly page: Page,
    private readonly arb: Record<string, string>,
    private readonly out: string,
  ) {}

  private readonly rnd = random(7);

  static async boot(browser: Browser, lang: string, theme: 'light' | 'dark') {
    const context = await browser.newContext({
      viewport: { width: 412, height: 915 },
      deviceScaleFactor: 2,
      locale: lang,
      colorScheme: theme,
    });
    const page = await context.newPage();
    const arb = JSON.parse(readFileSync(join(ARB_DIR, `app_${lang}.arb`), 'utf8'));
    await page.goto(BASE_URL, { waitUntil: 'domcontentloaded' });
    await page.waitForSelector('flutter-view, flt-glass-pane', { timeout: 60000 });
    await page.waitForSelector('flt-semantics-placeholder', { state: 'attached' });
    // The engine ignores a click on the placeholder that has no coordinates.
    await page.evaluate(() => {
      const el = document.querySelector('flt-semantics-placeholder')!;
      const r = el.getBoundingClientRect();
      el.dispatchEvent(new MouseEvent('click', {
        bubbles: true,
        clientX: r.left + r.width / 2,
        clientY: r.top + r.height / 2,
      }));
    });
    await page.waitForFunction(() => 'dartlodgeSim' in window, undefined, { timeout: 60000 });
    await page.waitForTimeout(1500);
    return new Shooter(page, arb, `screenshots/raw/${lang}/${theme}`);
  }

  /** Localized label, with its `{placeholder}` replaced by [arg]. */
  label(key: string, arg = ''): string {
    const value = this.arb[key];
    if (!value) throw new Error(`no ARB entry '${key}'`);
    return value.replace(/\{\w+\}/, arg);
  }

  button(name: string) {
    return this.page.getByRole('button', { name }).first();
  }

  async shot(name: string) {
    await this.page.waitForTimeout(900);
    await this.page.screenshot({ path: `${this.out}-${name}.png` });
  }

  sim(call: string) {
    return this.page.evaluate(`window.dartlodgeSim.${call}`);
  }

  private screenText() {
    return this.page.evaluate(() =>
      [...document.querySelectorAll('flt-semantics')]
        .map((e) => (e.getAttribute('aria-label') ?? '') + (e.childElementCount ? '' : e.textContent))
        .join('|'));
  }

  /**
   * Runs one sim call and waits until the screen shows its effect. `emit()`
   * and `advance()` resolve before they are applied, so without this the next
   * call can be dropped.
   */
  private async simAndSettle(call: string) {
    const before = await this.screenText();
    await this.sim(call);
    await expect.poll(() => this.screenText(), { timeout: 10000 }).not.toBe(before);
    await this.page.waitForTimeout(300);
  }

  /** Throws one visit; `next` hands the board to the next player. */
  async visit(darts: string[], next = true) {
    for (const d of darts) {
      const [x, y] = impact(d, this.rnd);
      await this.simAndSettle(`emit('${d}', ${x.toFixed(3)}, ${y.toFixed(3)})`);
    }
    if (next) await this.simAndSettle('advance()');
  }

  /** Manual scoring: hands the board to the next player. */
  async nextPlayer() {
    const next = this.button(this.label('gameNextPlayer'));
    // The button is rebuilt when the visit completes.
    await expect(next).toBeVisible();
    await this.page.waitForTimeout(300);
    await next.click({ force: true });
    await this.page.waitForTimeout(700);
  }

  async addPlayer(name: string) {
    await this.button(this.label('playersNewPlayer')).click();
    await this.page.getByRole('textbox', { name: this.label('setupPlayerNameLabel') }).fill(name);
    await this.button(this.label('playersCreatePlayer')).click();
    await this.page.waitForTimeout(500);
  }

  async start(game: string, variant: string | null, newPlayers: string[]) {
    await this.button(game).click();
    // Without a variant name, take the first card. The word order depends on
    // the language: "Select 501", "501 auswählen".
    const [before, after] = this.arb.setupSelectVariant.split('{title}');
    await this.page.getByRole('button', { name: new RegExp(`${before}${variant ?? '.+'}${after}`) })
      .first().click();
    for (const p of newPlayers) await this.addPlayer(p);
    await this.button(this.label('setupStartGame')).click();
  }

  async close() {
    await this.page.context().close();
  }
}

for (const lang of LANGS) {
  for (const theme of THEMES) {
    test.describe(`Store screenshots: ${lang}, ${theme}`, { tag: '@screenshots' }, () => {
      test('home and manual scoring boards', async ({ browser }) => {
        test.setTimeout(240000);
        const s = await Shooter.boot(browser, lang, theme);
        await s.shot('01-home');

        const tap = async (key: string, n: number) => {
          await s.button(`${s.label(key, String(n))} ${n}`).click();
          await s.page.waitForTimeout(500);
        };
        const next = async () => {
          await s.nextPlayer();
        };
        const triple = 'gameSegmentTriple';
        const double = 'gameSegmentDouble';
        const single = 'gameSegmentSingle';

        await s.start('X01', '501', ['Luke', 'Fallon']);
        await expect(s.button(s.label(triple, '20'))).toBeVisible({ timeout: 15000 });
        // Luke is left with 61 and one dart thrown, so the checkout shows.
        const legs = [
          [[triple, 20], [single, 20], [single, 20]],
          [[triple, 19], [single, 19], [single, 7]],
          [[triple, 20], [single, 20], [single, 5]],
          [[triple, 20], [single, 20], [single, 20]],
          [[triple, 19], [single, 19], [single, 19]],
          [[single, 20], [single, 5], [single, 20]],
          [[triple, 20], [single, 20], [single, 20]],
          [[triple, 20], [single, 1], [single, 20]],
          [[triple, 20]],
        ] as const;
        for (const [i, v] of legs.entries()) {
          for (const [k, n] of v) await tap(k, n);
          if (i < legs.length - 1) await next();
        }
        await s.shot('02-x01-board');
        await s.close();

        const c = await Shooter.boot(browser, lang, theme);
        const mark = async (key: string, n: number) => {
          await c.button(`${c.label(key, String(n))} ${n}`).click();
          await c.page.waitForTimeout(500);
        };
        await c.start('Cricket', null, ['Luke', 'Fallon']);
        await expect(c.button(c.label(triple, '20'))).toBeVisible({ timeout: 15000 });
        const visits = [
          [[triple, 20], [single, 20], [single, 19]],
          [[triple, 19], [double, 18], [single, 17]],
          [[triple, 18], [double, 19], [single, 20]],
          [[single, 18], [triple, 17], [single, 17]],
          [[triple, 16], [single, 17]],
        ] as const;
        for (const [i, v] of visits.entries()) {
          for (const [k, n] of v) await mark(k, n);
          if (i < visits.length - 1) {
            await c.nextPlayer();
          }
        }
        await c.shot('03-cricket-board');
        await c.close();
      });

      // Statistics, history and the heatmap need a played career: a series of
      // solo games, then a match between two players.
      test('heatmap, statistics and game detail', async ({ browser }) => {
        test.setTimeout(900000);
        const s = await Shooter.boot(browser, lang, theme);
        await s.sim('enableAutoScoring()');
        const board = () =>
          expect(s.button(s.label('autoScorerStartCamera'))).toBeVisible({ timeout: 15000 });
        const finish = async () => {
          await expect(s.button(s.label('statsPlayAgain'))).toBeVisible({ timeout: 20000 });
          // An unlocked achievement shows a snackbar for 4 s; keep it out of
          // the pictures.
          await s.page.waitForTimeout(6000);
        };

        // Every recipe sums to its starting score and finishes on a double.
        const solo: string[][][] = [
          [['T20', '20', '5'], ['20', '20', '1'], ['T20', '5', '20'], ['20', '14', 'D8'], ['20', 'D10']],
          [['T20', 'T20', '20'], ['T19', '20', '20'], ['T20', 'D2']],
          [['20', '20', '5'], ['T20', '20', '1'], ['19', 'T19', '20'], ['T19', 'D11']],
          [['T20', 'T20', 'T20'], ['T20', '5', '20'], ['MISS', 'D18']],
          [['20', '1', '20'], ['T20', '20', '20'], ['20', '5', 'T20'], ['T17', 'D12']],
          [['T20', '20', 'T19'], ['T20', '20', '20'], ['16', '16', 'D16']],
        ];
        for (const [g, recipe] of solo.entries()) {
          await s.start('X01', '301', g === 0 ? ['Luke'] : []);
          await board();
          for (const [i, v] of recipe.entries()) await s.visit(v, i < recipe.length - 1);
          await finish();
          await s.button(s.label('commonDone')).click();
          await expect(s.button('X01')).toBeVisible({ timeout: 15000 });
        }

        // The last player is already in the line-up, so only one is added.
        await s.start('X01', '501', ['Fallon']);
        await board();
        const luke = [['T20', '20', '20'], ['T20', 'T20', '5'], ['T20', 'T20', 'T20'], ['20', 'T20', 'D8']];
        const fallon = [['T20', '20', '5'], ['T19', '19', '7'], ['T20', 'T20', '1']];
        for (const [i, v] of luke.entries()) {
          await s.visit(v, i < luke.length - 1);
          if (i < fallon.length) await s.visit(fallon[i]);
        }
        await finish();
        await s.button(s.label('commonDone')).click();
        await expect(s.button('X01')).toBeVisible({ timeout: 15000 });

        await s.button(s.label('statsTitle')).click();
        await s.page.waitForTimeout(2000);
        await s.button('Luke').click();
        await s.page.waitForTimeout(3000);
        await s.shot('05-stats');
        // Scroll until the heatmap title is near the top of the screen.
        const title = s.page.getByText(s.label('statsHeatmapTitle')).first();
        await s.page.mouse.move(200, 560);
        for (let i = 0; i < 30; i++) {
          const box = await title.boundingBox().catch(() => null);
          if (box && box.y < 160) break;
          await s.page.mouse.wheel(0, 100);
          await s.page.waitForTimeout(200);
        }
        await s.shot('04-heatmap');

        await s.page.goto(`${BASE_URL}/#/`);
        await s.page.waitForTimeout(2000);
        await s.button(s.label('historyTitle')).click();
        await s.page.waitForTimeout(2500);
        await s.shot('07-history');
        await s.button('Fallon').click();
        await s.page.waitForTimeout(3000);
        await s.shot('06-game-detail');
        await s.close();
      });
    });
  }
}
