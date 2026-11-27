# Font & Notification Text Changes

## App-wide font: Inter
- Added `google_fonts` to `pubspec.yaml`.
- `lib/ui/theme.dart` (`buildTheme`): the theme is built as `base`, then `GoogleFonts.interTextTheme` is applied to every text style. Headings (display, headline, `titleLarge`) and the app bar title use `GoogleFonts.inter`.
- Fonts are fetched on first use and cached, so the first launch needs internet. To work fully offline, bundle the Inter files in `assets/fonts` and declare them under `fonts:` in `pubspec.yaml`.

## Text scaling cap
- `lib/main.dart`: `MediaQuery.withClampedTextScaling` limits system text scale to 0.9x–1.1x, so a large phone font setting no longer blows up lists and cards.

## Notification list sizes
`HistoryTile` in `lib/ui/detail_kit.dart` (used by other screens too):

| Element | Before | After |
|---|---|---|
| Sender name | 16 | 14 |
| Message text | 14.5 | 12.5 |
| Sentence (no name) | 13.5 | 12.5 |
| Time `(...)` | 13.5 | 12 |
| Meta line | 12 | 11 |
| Created at | 13 | 11.5 |
| Tag chip | 11.5 | 10.5 |

`lib/features/dashboard/notifications_screen.dart`: screen title is now size 17, weight w700.
