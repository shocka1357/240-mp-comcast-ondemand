# 240-MP: Comcast On Demand / i-Guide Plex Edition

A nostalgic mid-2000s **Comcast On Demand / i-Guide** Plex frontend built on [240-MP](https://github.com/anthonycaccese/240-MP) (C++ Qt6 + QML + mpv), designed CRT-first for 4:3 televisions on Raspberry Pi (3 / 4 / 5 headless EGLFS), macOS Apple Silicon, and Linux x86_64 / Steam Deck.

## Highlights

- **Boots Straight Into Comcast On Demand (Plex)**: Launches directly into the classic 2-column × 5-row glossy stadium-pill On Demand hub with zero VCR blue startup flash, while keeping full access to 240-MP System Settings, Remap Controls, App Updates, and the classic 240-MP module list.
- **Pixel-Authentic Mid-2000s i-Guide Chrome**:
  - Top-left navy header with the **Plex Classic** (`plex>` with gold chevron) logo by default (switchable to **Comcast Classic** red crescent in On Demand Settings, and automatically switching to the retro 2005–2011 **`You[Tube]`** logo inside YouTube), live local clock (`2:28pm`), and red square `ON DEMAND` badge (automatically switches to `TV GUIDE` inside Live TV).
  - Top-right Picture-in-Picture preview window showing live Plex movie/episode artwork, YouTube video thumbnails, and rotating featured barker promos (over a clean dark Comcast navy surface when artwork is unavailable).
  - Middle-left metallic steel-blue info banner showing section icon, pale-yellow focused title, ratings/runtime/HD metadata, and wrapped program synopsis.
  - Classic flat blue beveled stadium pills with creamy butter-yellow focus highlight and **`More ▼ Choices`** multi-page navigation.
  - 4:3-native stage proportions on CRT/4:3 displays, plus full-bleed edge-to-edge chrome bars with a centered 4:3 (or optional 16:9 Expanded) stage on widescreen HDTVs.
- **Baked-In YouTube On Demand**:
  - Dedicated **YouTube** pill right on Page 1 of the On Demand hub (and accessible from the Plex PIN sign-in screen too), displaying the authentic retro 2005–2011 **`You[Tube]`** header logo alongside the red `ON DEMAND` badge.
  - Full Comcast i-Guide styling across **Subscriptions**, **Channels** (with A–Z quick-jump), **Playlists** (`Play All` / `Shuffle`), **Watch Later** (Right arrow to save/remove), **History**, and **Resume Playback** prompts — complete with live YouTube video thumbnails in the PiP preview window.
- **Rich Live Plex Integration**:
  - Global **Find Shows** search (`Search TV & On Demand`) with D-pad on-screen keypad + direct hardware keyboard typing and persistent **Saved Searches**.
  - **Continue Watching**, **Movies**, **TV Shows**, **HD**, **Kids**, **Collections**, **Recently Added**, **Genres**, **Playlists**, **Networks & Studios**, **By Folder**, and **Unwatched** browsing.
  - **Program Info** screen with `Resume (MM:SS)` / `Watch`, `Play from Beginning`, Audio & Subtitle track selectors, `More Info` modal (cast, director, genres, studio, synopsis), Extras, and NFC Card Writing.
  - **Live TV Guide** (`TV GUIDE` badge) tuning Plex DVR channels via mpv.
  - Managed Plex Home user profiles with 4-digit Profile PIN entry, multi-server switching, automatic transcoding fallback on direct-play failure, and Plex Pass intro/credits skip.
- **Comcast On Demand Playback OSD**: Restyled `scripts/mpv-osc.lua` lower-third navy trick-play bar with butter-yellow progress bar, `PLAY / PAUSE / FF / REW` status, elapsed/remaining time, and Skip / Audio / Subtitles / Crop / Stop pills.
- **Full 240-MP Hardware Support Preserved**: Raspberry Pi 3/4/5 headless EGLFS + KMS/DRM `DisplayHandoff`, macOS ARM64 (`display_index`, native fullscreen), Linux x86_64 / Steam Deck AppImage, SDL2 gamepads & adaptive footer hints, and NFC card hand-off (`CardPlay` / `QueuePlay`).

## Building & Installing

See [BUILDING.md](BUILDING.md) and [INSTALL.md](INSTALL.md) for full instructions on Raspberry Pi OS (arm64), macOS (Apple Silicon), and Linux x86_64 / Steam Deck.

Quick Raspberry Pi OS (arm64) install from the latest release:

```bash
bash <(curl -fsSL https://github.com/shocka1357/240-mp-comcast-ondemand/releases/latest/download/install.sh)
```

## Credits & Attribution

- **Upstream Project**: This fork is built upon [anthonycaccese/240-MP](https://github.com/anthonycaccese/240-MP), licensed under the **GNU General Public License v3.0 (GPL-3.0)**. All credit for the 240-MP architecture, Raspberry Pi EGLFS/DRM hand-off, `MpvController`, `InputManager`, NFC reader integration, and module framework belongs to Anthony Caccese and upstream contributors.
- **Typography**:
  - `Liberation Sans` & `Liberation Sans Narrow` (SIL Open Font License v1.1) — license text: [assets/fonts/LICENSE-liberation.txt](assets/fonts/LICENSE-liberation.txt)
  - `VCR OSD Mono` by Riciery Santos Leal (mrmanet) — license text: [assets/fonts/LICENSE-vcr-osd-mono.txt](assets/fonts/LICENSE-vcr-osd-mono.txt)
  - `GNU Unifont` (SIL Open Font License v1.1) — license text: [assets/fonts/LICENSE-unifont.txt](assets/fonts/LICENSE-unifont.txt)
- Powered by [Qt 6](https://www.qt.io/), [mpv](https://mpv.io/), and [SDL2](https://www.libsdl.org/).

## License

This project is licensed under the **GNU General Public License v3.0 (GPL-3.0)** — see [LICENSE](LICENSE) for full terms. In accordance with GPL-3.0, this fork preserves upstream attribution and makes all modified source code available under the same license.
