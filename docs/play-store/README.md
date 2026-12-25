# Play Store listing

- `store-listings.md`: the texts, in the 7 languages of the app.
- The images are generated, not committed. They show the dark theme.

## Generate the images

Serve the simulator web build on port 6780 (see `docs/E2E_REGRESSION.md`), then:

```bash
cd e2e
SHOT_LANGS=en,fr,de,es,it,nl,pt npx playwright test --grep @screenshots
node compose-store-images.mjs
```

The first command plays the games and captures the screens (about 4 minutes per
language). The second one frames them, in `e2e/screenshots/store/`:

| File | Size | Play Console field |
|---|---|---|
| `icon-512.png` | 512 × 512 | App icon |
| `<lang>/feature-graphic.png` | 1024 × 500 | Feature graphic |
| `<lang>/phone-01…06-*.png` | 1080 × 1920 | Phone screenshots |
| `<lang>/tablet7-01…06-*.png` | 1200 × 1920 | 7-inch tablet screenshots |
| `<lang>/tablet10-01…06-*.png` | 1600 × 2560 | 10-inch tablet screenshots |

The captions are in `e2e/compose-store-images.mjs`. The camera feature is always
labelled beta.

The English captures (`e2e/screenshots/raw/en/`) are also the ones of the
landing page, `web_extra/landing/shots/`: copy them by hand when they change.
