# 🥚 iVidigotchy

> The classic virtual pet, natively reimagined for iOS and iPadOS with SwiftUI and SpriteKit.

[![Report Bug](https://img.shields.io/badge/Report-Bug-red)](https://github.com/VidiPT89/iVidigotchy/issues) [![Request Feature](https://img.shields.io/badge/Request-Feature-blue)](https://github.com/VidiPT89/iVidigotchy/issues)

## ✨ Features

- ✅ Full life cycle: egg, baby, child, teen, adult and senior, with a hatching animation and evolution cutscenes
- ✅ Branching evolutions: the adult form depends on how well the pet was cared for (8 possible forms)
- ✅ Six live needs: hunger, happiness, energy, hygiene, health and discipline
- ✅ Real-time simulation that keeps running while the app is closed, with an offline catch-up summary
- ✅ Care actions: twelve foods across meals, fruit and treats, baths in the tub, cleaning, medicine, bedtime tucked into bed and discipline
- ✅ Your own routine: pick bedtime and wake-up time, or turn on gentle mode for holidays and younger players
- ✅ Three daily goals with coins, a bonus and a streak
- ✅ Families: each egg inherits the colours of the pet before it
- ✅ Form collection with hints for the ones still to discover, and a note on how the upbringing is going
- ✅ Every pet has its own favourite food, marked with a heart once you know it
- ✅ Four mini-games to play with the pet: Left or Right, Catch the Stars, Rhythm Tap and Sequence, with records and rising levels
- ✅ Fully procedural, animated pet: idle breathing, blinking, bouncing, moods, reactions and sleep states
- ✅ Thought bubble that shows what your pet wants right now
- ✅ Five furnished rooms to swipe through or pick from a menu: living room, kitchen, bedroom, bathroom and garden
- ✅ Dynamic day and night cycle, weather ambience, and hats, wallpapers and room decorations bought with coins, with hats tried on in the shop
- ✅ Local notifications when the pet needs you, quiet at night, with a last call before it is too late and buttons to answer them without opening the app
- ✅ Optional retro reminder sound: three synthesized beeps instead of the system sound
- ✅ iCloud sync: the same pet and family album on your iPhone and iPad
- ✅ Rename your pet any time from its status card
- ✅ Interactive Home Screen widget: see its needs and feed, clean or cure it without opening the app, plus Lock Screen widgets for the most urgent need
- ✅ Siri and Shortcuts: ask how your pet is, feed it or clean up
- ✅ Share a picture card of your pet
- ✅ Fluid SpriteKit effects: particles, hearts, bubbles, confetti and evolution flashes
- ✅ Procedurally synthesized sound effects and music, with custom Core Haptics patterns
- ✅ Adaptive layout for iPhone and iPad, portrait and landscape
- ✅ Animated splash screen with developer credits, then straight into the main screen
- ✅ Runtime language switch: Português (PT-PT) and English, independent of the system locale (dates included)
- ✅ Dark mode, Light mode and System mode
- ✅ Colour identity taken from [ividi.dev](https://ividi.dev/): burnt orange, amber and near-black
- ✅ Life journal organised by pet, family album of past pets, lifetime stats and achievements
- ✅ Accessibility: VoiceOver labels in the app and in every widget (each meter says what it measures and how full it is), Dynamic Type and Reduce Motion support
- ✅ Every mini-game can be played without seeing the screen: with VoiceOver on, Rhythm Tap beeps on each beat and Catch the Stars beeps towards the next star

## 🛠️ Tech Stack

| Category     | Technology                                  |
| ------------ | ------------------------------------------- |
| Language     | Swift 6                                     |
| UI           | SwiftUI                                     |
| Graphics     | SpriteKit                                   |
| Architecture | MVVM + UI-free simulation core              |
| Persistence  | Codable save in App Group; SwiftData journal and album |
| Sync         | iCloud key-value storage                    |
| Widgets      | WidgetKit, App Intents                      |
| Audio        | AVAudioEngine (synthesized, no audio files) |
| Haptics      | Core Haptics                                |
| Project      | XcodeGen                                    |
| Min. iOS     | 17.0                                        |

## 🚀 Quick Start

### Prerequisites

- macOS with Xcode 16+
- iOS 17+ Simulator or device (iPhone or iPad)

### Installation

```bash
git clone https://github.com/VidiPT89/iVidigotchy.git
cd iVidigotchy
open iVidigotchy.xcodeproj
```

Build and run (`⌘R`) on the simulator or a connected device.

> The Xcode project is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen) from `project.yml`. If you add or move Swift files, regenerate it with `xcodegen generate`.

## 📖 Usage

1. Tap the egg to start a new life and give your pet a name
2. Keep an eye on the needs panel: hunger, happiness, energy, hygiene, health and discipline
3. Feed, bathe, clean and play with your pet before any need runs out
4. Turn the lights off when it falls asleep and give it medicine when it gets sick
5. Good care leads to rarer evolutions, while neglect leads to grumpier ones

Language, appearance, notifications, sound, music and haptics are all adjustable in Settings.

## 🎮 Controls

| Input                 | Action                              |
| --------------------- | ----------------------------------- |
| Tap the pet           | Pet it and see its reaction         |
| Action bar buttons    | Feed, play, clean, bathe, heal, sleep |
| Drag food to the pet  | Feed by hand (meals, fruit, treats) |
| Swipe on the room     | Switch between rooms                |
| Tap the room name     | Pick a room from a menu             |
| Press and hold a reminder | Care for the pet from the notification |
| Long press the pet    | Open its status card                |

## 🧪 Testing

```bash
xcodebuild -project iVidigotchy.xcodeproj -scheme iVidigotchy \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test
```

The same command also runs the interface tests, which read the screens the way VoiceOver does: every meter must say what it measures, and Apple's accessibility audit must find no element without a description and no button that only answers on its letters.

The suite covers simulation, routine, daily goals, family, widget, reminder and Siri care, life cycle, economy, save compatibility, cloud merge rules, localisation and app actions, including stale mini-game callbacks, explicit cloud resets, changes between simulation ticks, literal journal names, bounded needs and offline farewells.

The current pet, inventory, lifetime stats, family album, discovered forms and records sync through iCloud. The journal remains local to each device. Concurrent play on two devices uses save replacement rather than merging individual actions. Explicit resets are recorded so older saves cannot restore erased progress; use the updated app on both devices. Interrupted sequence previews replay on return, and Catch the Stars pauses while the app is inactive. Updating from 1.0.0 and iCloud delivery were confirmed on a physical iPhone and iPad. Physical-device checks are still needed for Siri, tilt control, audio interruptions and haptics.

## 🔒 Privacy

iVidigotchy collects no personal data. See [PRIVACY.md](PRIVACY.md).

## 📄 License

Distributed under the MIT License. See [LICENSE](LICENSE) for details.

## 👨‍💻 Author

**David Arsénio Martins**

- 🌐 Website: [ividi.dev](https://ividi.dev/)
- 🐙 GitHub: [@VidiPT89](https://github.com/VidiPT89/)

## 🤝 Contributing

Contributions, issues and feature requests are welcome. Feel free to check the [issues page](https://github.com/VidiPT89/iVidigotchy/issues).

---

<p align="center">
  Developed by <a href="https://ividi.dev">David Arsénio Martins</a>
</p>

<p align="center">
  ⭐ If you like this project, give it a star!
</p>
