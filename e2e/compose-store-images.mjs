/**
 * Frames the raw captures of capture-screenshots.spec.ts into the images of the
 * Play Store listing: caption above the phone screen, in the app's own colours
 * and font.
 *
 *   node compose-store-images.mjs            # every language found in raw/
 *   node compose-store-images.mjs en fr
 *
 * Input:  screenshots/raw/<lang>/dark-*.png
 * Output: screenshots/store/<lang>/{phone,tablet}-*.png,
 *         screenshots/store/<lang>/feature-graphic.png,
 *         screenshots/store/icon-512.png                       (all gitignored)
 *
 * Sizes follow the Play Console: screenshots in 9:16 (phone and 7" tablet
 * 1080x1920, 10" tablet 1440x2560), feature graphic 1024x500, icon 512x512
 * with an alpha channel.
 */

import { existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from '@playwright/test';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..');
const RAW = join(HERE, 'screenshots/raw');
const OUT = join(HERE, 'screenshots/store');

// Dark theme of docs/design/DESIGN_SYSTEM.md §2.1.
const SURFACE = '#22302E';
const TONE = '#2D3D3A';
const TEXT = '#F4F3EC';
const TEXT_SECONDARY = '#B6C2BE';
const OUTLINE = '#6F827E';
const ACCENT = '#FFDD6E';

const FORMATS = {
  phone: { w: 1080, h: 1920, caption: 72, top: 86, screenTop: 318, screen: 700 },
  tablet: { w: 1440, h: 2560, caption: 96, top: 114, screenTop: 424, screen: 934 },
};

/** Play Store image name → raw capture. The heatmap needs the camera (beta). */
const SHOTS = [
  '01-home',
  '02-x01-board',
  '03-cricket-board',
  '04-heatmap',
  '05-stats',
  '06-game-detail',
];
const BETA_SHOT = '04-heatmap';

/** One caption per entry of SHOTS, then the line of the feature graphic. */
const COPY = {
  en: ['Every darts game in one app', 'Fast, focused scoring', 'Cricket: standard, cut-throat and more', 'See where every dart lands', 'Stats that update as you play', 'Full history, leg by leg', 'Score. Track. Improve.'],
  fr: ['Tous les jeux de fléchettes dans une appli', 'Un comptage rapide et précis', 'Cricket : standard, cut-throat et plus', 'Voyez où chaque fléchette se plante', 'Des stats qui se mettent à jour en jouant', 'Historique complet, leg par leg', 'Comptez. Suivez. Progressez.'],
  de: ['Alle Dart-Spiele in einer App', 'Schnelles, gezieltes Zählen', 'Cricket: Standard, Cut-Throat und mehr', 'Sieh, wo jeder Dart landet', 'Statistiken, die sich beim Spielen aktualisieren', 'Vollständiger Verlauf, Leg für Leg', 'Zählen. Verfolgen. Verbessern.'],
  es: ['Todos los juegos de dardos en una app', 'Puntuación rápida y precisa', 'Cricket: estándar, cut-throat y más', 'Mira dónde cae cada dardo', 'Estadísticas que se actualizan al jugar', 'Historial completo, leg a leg', 'Anota. Sigue. Mejora.'],
  it: ["Tutti i giochi di freccette in un'app", 'Punteggio rapido e preciso', 'Cricket: standard, cut-throat e altro', 'Guarda dove cade ogni freccetta', 'Statistiche che si aggiornano mentre giochi', 'Cronologia completa, leg per leg', 'Segna. Monitora. Migliora.'],
  nl: ['Alle dartspellen in één app', 'Snel en gericht scoren', 'Cricket: standaard, cut-throat en meer', 'Zie waar elke dart landt', 'Statistieken die meelopen terwijl je speelt', 'Volledige geschiedenis, leg voor leg', 'Scoren. Volgen. Verbeteren.'],
  pt: ['Todos os jogos de dardos numa app', 'Pontuação rápida e focada', 'Cricket: padrão, cut-throat e mais', 'Veja onde cada dardo acerta', 'Estatísticas que se atualizam enquanto joga', 'Histórico completo, leg a leg', 'Pontue. Acompanhe. Melhore.'],
};

const dataUri = (path, type) => `data:${type};base64,${readFileSync(path).toString('base64')}`;
const png = (path) => dataUri(path, 'image/png');
const font = (name) =>
  dataUri(join(ROOT, `assets/fonts/barlow_semi_condensed/BarlowSemiCondensed-${name}.ttf`), 'font/ttf');

const STYLE = `
  @font-face { font-family: Barlow; font-weight: 500; src: url(${font('Medium')}); }
  @font-face { font-family: Barlow; font-weight: 600; src: url(${font('SemiBold')}); }
  * { margin: 0; box-sizing: border-box; }
  body { background: ${SURFACE}; color: ${TEXT}; font-family: Barlow; font-weight: 600; overflow: hidden; }
  /* The board of the app icon, as a faint shape behind the screen. */
  .board { position: absolute; background: ${TONE};
    -webkit-mask: url(${png(join(ROOT, 'app_icon_monochrome.png'))}) center/contain no-repeat; }
  .screen { position: absolute; display: block; border: 2px solid ${OUTLINE}; }
`;

const storeShot = (f, caption, image, beta) => `<style>${STYLE}
  .board { width: ${f.w * 1.5}px; height: ${f.w * 1.5}px; left: ${f.w * 0.1}px; top: ${f.h * 0.3}px; }
  h1 { position: absolute; left: ${f.w * 0.06}px; right: ${f.w * 0.06}px; top: ${f.top}px;
    height: ${f.screenTop - f.top - 40}px; display: flex; flex-direction: column; justify-content: center;
    align-items: center; gap: ${f.caption * 0.16}px;
    text-align: center; text-wrap: balance; font-size: ${f.caption}px; line-height: 1.12; font-weight: 600; }
  .beta { font-size: ${f.caption * 0.5}px; line-height: 1.2; color: ${ACCENT}; border: 3px solid ${ACCENT};
    border-radius: ${f.caption * 0.14}px; padding: 0 ${f.caption * 0.2}px; }
  .screen { width: ${f.screen}px; left: ${(f.w - f.screen) / 2}px; top: ${f.screenTop}px; border-radius: ${f.screen * 0.05}px; }
</style><div class="board"></div><h1><span>${caption}</span>${beta ? '<span class="beta">Beta</span>' : ''}</h1>
<img class="screen" src="${image}">`;

const featureGraphic = (line, image) => `<style>${STYLE}
  .board { width: 760px; height: 760px; left: 420px; top: -130px; }
  .text { position: absolute; left: 64px; top: 0; height: 500px; display: flex; flex-direction: column; justify-content: center; }
  h1 { font-size: 112px; line-height: 1.1; font-weight: 600; }
  p { font-size: 40px; font-weight: 500; color: ${TEXT_SECONDARY}; margin-top: 10px; }
  .screen { width: 300px; left: 660px; top: 48px; border-radius: 18px; }
</style><div class="board"></div><div class="text"><h1>DartLodge</h1><p>${line}</p></div>
<img class="screen" src="${image}">`;

const langs = process.argv.length > 2 ? process.argv.slice(2) : readdirSync(RAW).filter((l) => l in COPY);
const browser = await chromium.launch();
const page = await browser.newPage();

async function render(html, w, h, path) {
  await page.setViewportSize({ width: w, height: h });
  await page.setContent(`<!DOCTYPE html>${html}`);
  await page.evaluate(() => Promise.all([
    document.fonts.ready,
    ...[...document.images].map((i) => i.decode()),
  ]));
  await page.screenshot({ path });
}

for (const lang of langs) {
  if (!COPY[lang]) throw new Error(`no captions for '${lang}'`);
  mkdirSync(join(OUT, lang), { recursive: true });
  for (const [i, shot] of SHOTS.entries()) {
    const raw = join(RAW, lang, `dark-${shot}.png`);
    if (!existsSync(raw)) throw new Error(`missing capture ${raw}: run capture-screenshots.spec.ts first`);
    for (const [name, format] of Object.entries(FORMATS)) {
      await render(
        storeShot(format, COPY[lang][i], png(raw), shot === BETA_SHOT),
        format.w, format.h, join(OUT, lang, `${name}-${shot}.png`));
    }
  }
  await render(
    featureGraphic(COPY[lang].at(-1), png(join(RAW, lang, 'dark-02-x01-board.png'))),
    1024, 500, join(OUT, lang, 'feature-graphic.png'));
  console.log(`${lang}: done`);
}

// Through a canvas: a screenshot of an opaque page has no alpha channel.
const icon = await page.evaluate(async (src) => {
  const image = new Image();
  image.src = src;
  await image.decode();
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = 512;
  const context = canvas.getContext('2d');
  context.imageSmoothingQuality = 'high';
  context.drawImage(image, 0, 0, 512, 512);
  return canvas.toDataURL('image/png').split(',')[1];
}, png(join(ROOT, 'app_icon.png')));
writeFileSync(join(OUT, 'icon-512.png'), Buffer.from(icon, 'base64'));
await browser.close();
