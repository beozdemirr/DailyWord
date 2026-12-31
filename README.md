# Daily Word

[Türkçe](README.tr.md)

An offline iPhone app that shows Turkish speakers a few English words each day at their own level (A1–C2), in the app and in Home Screen and Lock Screen widgets.

It is a personal learning project and is not on the App Store. The interface is in Turkish.

| Today | Word | Crossword | Statistics |
| --- | --- | --- | --- |
| <img src="docs/images/today.png" width="160" alt="Today screen with the current word and the day's word list"> | <img src="docs/images/word.png" width="160" alt="Word screen with meaning, pronunciation and example sentences"> | <img src="docs/images/crossword.png" width="160" alt="Crossword with Turkish clues and one solved English word"> | <img src="docs/images/stats.png" width="160" alt="Statistics screen with streak and weekly chart"> |
| <img src="docs/images/today-dark.png" width="160" alt="Today screen with the current word and the day's word list, dark theme"> | <img src="docs/images/word-dark.png" width="160" alt="Word screen with meaning, pronunciation and example sentences, dark theme"> | <img src="docs/images/crossword-dark.png" width="160" alt="Crossword with Turkish clues and one solved English word, dark theme"> | <img src="docs/images/stats-dark.png" width="160" alt="Statistics screen with streak and weekly chart, dark theme"> |

Widgets:

| Home Screen | Home Screen, dark | Lock Screen |
| --- | --- | --- |
| <img src="docs/images/widget.png" width="160" alt="Medium widget on the Home Screen"> | <img src="docs/images/widget-dark.png" width="160" alt="Medium widget on the Home Screen, dark theme"> | <img src="docs/images/lockscreen.png" width="160" alt="Lock Screen with the rectangular widget showing a word and its meaning"> |

## Features

- **Daily words:** 1–10 words a day from the selected level. The current word changes at regular intervals, starting at a time you choose.
- **Home Screen widgets:** small, medium and large. Tapping one opens its word.
- **Lock Screen widgets:** rectangular (word and meaning), circular (word only) and inline (word and meaning on one line).
- **Word details:** Turkish meaning, IPA, part of speech, spoken pronunciation and two translated example sentences.
- **Placement test:** 18 questions that suggest a starting level.
- **Spaced review:** words marked as learned come back after 1, 3, 7, 14, 30 and 60 days. A wrong answer moves the word back to 1 day.
- **Games:** multiple choice, matching, and a crossword playable in English or Turkish.
- **Archive:** all words, filtered by level and learning status.
- **Statistics:** streak, words learned in the last 7 days and success rate per game.
- **Themes:** light, dark or system.

The app includes 1,000 words:

| A1 | A2 | B1 | B2 | C1 | C2 |
| --- | --- | --- | --- | --- | --- |
| 150 | 200 | 250 | 200 | 120 | 80 |

## Built with

- Swift and SwiftUI
- WidgetKit, with an App Group to share the daily plan with the widget
- SwiftData for learning records
- Swift Charts for statistics
- AVFoundation for pronunciation
- XCTest for unit tests

There are no third-party dependencies.

## Requirements

- A Mac with Xcode. The project was last built with Xcode 27.2.
- iOS 17.0 or later
- An Apple ID to install on a real iPhone. A free account is enough.

## Setup

### Simulator

```bash
git clone https://github.com/beozdemirr/DailyWord.git
cd DailyWord
open DailyWord.xcodeproj
```

Select the `DailyWord` scheme and an iPhone simulator, then press Cmd+R. No signing changes are needed.

### iPhone

Bundle identifiers and App Groups belong to one developer account, so replace them with your own.

1. In Xcode, add your Apple ID under **Settings > Accounts**.
2. In the project's **Signing & Capabilities** tab, select your team for `DailyWord`, `DailyWordWidgetExtension` and `DailyWordTests`.
3. Change the bundle identifiers. The widget's must start with the app's:

   | Target | Example |
   | --- | --- |
   | `DailyWord` | `com.yourname.dailyword` |
   | `DailyWordWidgetExtension` | `com.yourname.dailyword.widget` |
   | `DailyWordTests` | `com.yourname.dailyword.tests` |

4. Replace `group.com.burakdw.dailyword` with your own identifier, such as `group.com.yourname.dailyword`, in all three files:
   - `Config/App.entitlements`
   - `Config/Widget.entitlements`
   - `Shared/AppGroup.swift`
5. Connect the iPhone, turn on **Settings > Privacy & Security > Developer Mode** on it, and run the app from Xcode.
6. If iOS blocks the app, trust your certificate under **Settings > General > VPN & Device Management**.

If the widget shows "Veri yok" (no data), open the app once. If it stays that way, check that the App Group identifier is the same in all three files.

## Project structure

```text
DailyWord/          App screens, games, learning records and theme
DailyWordWidget/    Home Screen and Lock Screen widgets
Shared/             Code and data used by both the app and the widget
  Planner.swift     Daily word selection and schedule
  words.json        Word list
DailyWordTests/     Unit tests
Config/             Entitlements and the widget's Info.plist
docs/images/        Screenshots
```

## Tests

Press Cmd+U in Xcode, or run:

```bash
xcodebuild test -project DailyWord.xcodeproj -scheme DailyWord -destination 'platform=iOS Simulator,name=iPhone 17'
```

If you don't have an iPhone 17 simulator, use a name from `xcrun simctl list devices available`.

The tests cover the word data, daily word selection, level filtering and word change times.

## Known limitations

- iPhone only, in portrait orientation.
- The interface and word meanings are only in Turkish.
- Learning progress stays on the device. There is no sync or export.
- Apps installed with a free Apple account expire after 7 days and must be run from Xcode again.

## Credits

The word list, translations and example sentences were generated with Claude and may contain mistakes. The app icon was generated with Gemini.

## License

[MIT](LICENSE)
