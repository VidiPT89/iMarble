<p align="center"><img src="docs/icon.png" width="160" alt="iMarble app icon"></p>

# 🟠 iMarble

> A glass marble, a chalk ring and the schoolyard dust. The Portuguese berlinde of the 60s, 70s, 80s and 90s, back in your hand, for iPhone and iPad.

[![Download on the App Store](https://img.shields.io/badge/App_Store-Download-black?logo=apple)](https://apps.apple.com/app/id6845324993) [![Report Bug](https://img.shields.io/badge/Report-Bug-red)](https://github.com/VidiPT89/iMarble/issues) [![Request Feature](https://img.shields.io/badge/Request-Feature-blue)](https://github.com/VidiPT89/iMarble/issues)

<p align="center">
  <img src="docs/screenshots/home.png" width="230" alt="Home screen">
  <img src="docs/screenshots/match.png" width="230" alt="A match of The Triangle">
  <img src="docs/screenshots/covas.png" width="230" alt="A match of Three Holes">
  <img src="docs/screenshots/collection.png" width="230" alt="Collection">
</p>

## ✨ Features

- ✅ Five schoolyard games: **The Ring**, **The Hole**, **The Line**, **The Triangle** and **Three Holes** (the traditional *três covas*), each with a short rules card before the match
- ✅ A shooter you pull back and release, with a short aim line, a rubber band that thickens with power and a slight curve when you catch the marble off centre
- ✅ Knock a marble out and you shoot again from where the shooter stopped; if the shooter stays in the ring, the turn is burnt
- ✅ First to two hands (first to five points in The Hole, one full game in Three Holes), with a sudden hand after two draws in a row; in the single-game modes a toss decides who starts
- ✅ A rival that flicks by the same rules and the same physics, in three levels: Kid, Rival and Schoolyard Champion
- ✅ Four decades, from the 60s to the 90s, each with its own ground, light and glass, and the same rules
- ✅ Schoolyard of the Day: one seeded match per calendar day, the same on every device, with a streak of days
- ✅ Friendly play, or for keeps with a pouch that never takes your shooter
- ✅ Thirteen glass designs to unlock, all drawn in code; they are cosmetic and never change the flick
- ✅ A short opening presentation, then straight into the home screen
- ✅ Language in Settings: Português (PT-PT) and English, independent of the system language
- ✅ Dark mode, Light mode and System mode, in Settings
- ✅ Colour identity taken from [ividi.dev](https://ividi.dev/): burnt orange, amber and near-black
- ✅ Synthesised sound (no audio files) and haptic feedback, both optional
- ✅ VoiceOver labels, Reduce Motion support, and layouts for iPhone and iPad
- ✅ Offline play, no accounts, no ads and no analytics

## 🛠️ Tech Stack

| Category     | Technology                                           |
| ------------ | ---------------------------------------------------- |
| Language     | Swift                                                |
| UI           | SwiftUI and Canvas                                   |
| Architecture | Observation, with a UI-free, fixed-step rules engine |
| Physics      | Custom 2D engine at 120 steps per second             |
| Audio        | AVAudioEngine, synthesised, no audio files           |
| Haptics      | UIKit feedback generators                            |
| Storage      | UserDefaults, on device                              |
| Project      | XcodeGen                                             |
| Min. iOS     | 17.0, iPhone and iPad                                |

## 🚀 Quick Start

**Requirements:** Xcode 15 or later, iOS 17 or later.

1. Clone the repository:

   ```bash
   git clone https://github.com/VidiPT89/iMarble.git
   cd iMarble
   ```

2. Open the project:

   ```bash
   open iMarble.xcodeproj
   ```

3. Select the `iMarble` scheme and run with `⌘R`.

For a physical device, set your own team in `DEVELOPMENT_TEAM` in `project.yml` (then `xcodegen generate`) or under Signing & Capabilities.

To build without signing:

```bash
xcodebuild -project iMarble.xcodeproj -scheme iMarble \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

## 📖 Usage

From home, turn the decade dial to the 60s, 70s, 80s or 90s, then tap **Play** or pick a mode. Read the rules card, choose Kid, Rival or Schoolyard Champion, and leave **For keeps** off if you want a friendly match.

Touch your shooter, pull back and release. In **The Ring** and **The Triangle**, a marble that leaves the chalk is yours, and you shoot again from where the shooter stopped. If the shooter stays inside, the turn is burnt. In **The Hole**, sink the marbles around the hole: each is a point, your shooter falling in is two. In **The Line**, knock them over the far chalk without crossing it yourself. In **Three Holes**, roll your marble into hole 1, 2 and 3 and back to 2 and 1; each hole made lets you play on from inside it, and your marble stays where it stops between turns. Finish the run and you are the matador: hit the rival's marble to win.

**Schoolyard of the Day** is one seeded match for the calendar day. **Collection** shows every glass you have opened; tap one to use it as your shooter. **Records** keeps hands, wins and the daily streak on the device. **Settings** is where you choose Português (PT-PT) or English, and Dark, Light or System appearance, plus sound, haptics, flick sensitivity, the aim line and the hand for the pause button.

## 🧪 Testing

The engine, rules, rival, storage and text catalogue are tested on macOS, without a simulator:

```bash
./scripts/test.sh
```

The checks cover the flick, collisions and the lip, every mode, the hole capture, burnt shots, continuations, draws and the sudden hand, the rival at each level, friendly and for-keeps pouches, the daily layout for a given date, old saves, and that every user-facing string exists in both languages.

In Xcode, `⌘U` runs those same tests plus interface tests on the simulator: starting, pausing and leaving a match, a real pull and release on the board, switching language and appearance, the collection and records on a fresh install, and landscape on iPad.

## 📄 License

Distributed under the MIT License. See [LICENSE](LICENSE) for details.

## 👨‍💻 Author

**David Arsénio Martins**

🌐 Website: [ividi.dev](https://ividi.dev/)
🐙 GitHub: [@VidiPT89](https://github.com/VidiPT89/)

## 🤝 Contributing

Issues and feature requests are welcome on the [issues page](https://github.com/VidiPT89/iMarble/issues).

---

<p align="center">Developed by <a href="https://ividi.dev/">David Arsénio Martins</a></p>
<p align="center">If you like this project, consider giving it a ⭐</p>
