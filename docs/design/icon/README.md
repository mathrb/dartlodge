# App icon

A chalk board on slate with a yellow chalk dart. The board is exactly centred
and the dart sticks out at the top right: do not re-centre the whole drawing.

| Source | Rendered to (1024 × 1024) | Used for |
|---|---|---|
| `app_icon.svg` | `app_icon.png` | web icons, legacy Android icon, store icon |
| `app_icon_foreground.svg` | `app_icon_foreground.png` | Android adaptive icon, over `#22302E` |
| `app_icon_monochrome.svg` | `app_icon_monochrome.png` | Android themed icon (only the alpha counts) |

The PNG files live at the repository root and `flutter_launcher_icons` (see
`pubspec.yaml`) turns them into the platform icons. In the foreground and
monochrome files the gap around the dart is a mask, so it is really
transparent.

The default 16 % inset of `flutter_launcher_icons` keeps the whole drawing,
dart included, inside the 66 dp safe zone of the adaptive icon. Check a circle
mask after any change.

The SVG files use filters for the chalk grain: render them in a browser (for
example a Playwright screenshot with `omitBackground: true`), because most
other SVG renderers ignore or alter the filters.

`web_extra/landing/favicon.svg` is a simplified drawing for very small sizes.
