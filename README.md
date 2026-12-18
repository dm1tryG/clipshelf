# ClipShelf — clipboard manager for macOS

[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-000000?logo=apple&logoColor=white)](#)
[![Swift 6](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)](https://www.swift.org)
[![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-0A84FF?logo=swift&logoColor=white)](#)
[![Release 0.1.0](https://img.shields.io/badge/release-v0.1.0-4F46E5)](https://github.com/dm1tryG/clipshelf/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-22C55E)](LICENSE)
[![PRs welcome](https://img.shields.io/badge/PRs-welcome-F59E0B)](CONTRIBUTING.md)

**ClipShelf** is a free, open-source **clipboard manager for Mac**, written 100% in **Swift** and **SwiftUI**.
It keeps your **clipboard history** (text, links, images and files) on a shelf at the bottom of the screen.
Press **⌘⇧P** to open it, pick a card, and paste it into any app.

## Features

- **Clipboard history** for text, links, images and files, with search as you type
- **Paste multiple items** at once: texts as one block, images one by one
- **Boards** (pinboards) for snippets you reuse, with drag and drop
- **Link previews** like in iMessage, image thumbnails, app icons on every card
- **Keyboard-first**: global shortcut ⌘⇧P, arrows, Enter, ⌘1–9
- **Private**: history stays on your Mac, password managers are skipped
- Native **menu bar app** with a **Liquid Glass** panel on macOS 26, light and dark mode
- Works on **macOS 14 Sonoma** and newer

## 1. Paste from clipboard history

Press **⌘⇧P**, move with **← →**, then press **Enter**: the card is pasted where your cursor is.
Images paste the same way.

![ClipShelf clipboard manager for macOS: paste text and images from clipboard history](docs/media/1-paste.gif)

## 2. Paste multiple items at once

**⌘-click** (or **⇧ ← →**) to pick several cards, then press **Enter**.
Texts are pasted as one block, one card per line; images are pasted one by one.
**⌘C** copies the picked cards, so you can paste them later with a normal **⌘V**.

![ClipShelf: paste multiple clipboard items at once and copy an image on Mac](docs/media/2-several.gif)

## 3. Boards for snippets

Drag a card onto a tab to keep it on a board, for example "Snippets" or "Design".
Click **＋** to make a board; right-click a tab to rename or delete it.
Boards survive **Clear History**.

![ClipShelf boards: save clipboard snippets with drag and drop](docs/media/3-boards.gif)

## Keyboard shortcuts

| Key | What it does |
|-----|--------------|
| ⌘⇧P | Open or close the shelf |
| ← → | Move between cards (⇧ to pick several) |
| Enter or ⌘V | Paste the picked cards |
| ⌘1 … ⌘9 | Paste card 1 … 9 at once |
| ⌘C | Copy the picked cards |
| ⌘⌫ | Delete the card (on a board: take it off the board) |
| ⌘← ⌘→ | Switch between Clipboard and boards |
| Type anything | Search |
| Esc | Close |

## Contributing

Issues and pull requests are welcome, see [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE). Third-party licenses: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
