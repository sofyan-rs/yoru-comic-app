<div align="center">
  <img src="linux/packaging/yoru.png" width="120" alt="Yoru logo">
  <h1>Yoru</h1>
  <p>
    <a href="https://github.com/sofyan-rs/yoru-comic-app/releases/latest"><img src="https://img.shields.io/github/v/release/sofyan-rs/yoru-comic-app?label=latest&color=e5211c&labelColor=000000&style=for-the-badge&logo=github" alt="Latest release"></a>&nbsp;&nbsp;
    <a href="LICENSE"><img src="https://img.shields.io/github/license/sofyan-rs/yoru-comic-app?color=ffffff&labelColor=000000&style=for-the-badge" alt="License: GPL-3.0"></a>
  </p>
  <p>
    <a href="https://ko-fi.com/Q7Q02B3OYT"><img src="https://ko-fi.com/img/githubbutton_sm.svg" alt="Support me on Ko-fi"></a>
  </p>
</div>

A reader for manga, manhwa and manhua. Sources are small JavaScript extensions installed from an extension repo, so new sites need no app update. Read online or offline, keep a library of bookmarks, categories and history, and back it up to a file or sync it through your own Google Drive. More on the [website](https://yoru.kurodev.org).

## Download

Get it from [Releases](https://github.com/sofyan-rs/yoru-comic-app/releases). The app updates itself.

| Platform | File                         | Notes                                                                                                                                          |
| -------- | ---------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------- |
| Android  | `.apk` (`arm64-v8a` for most) | Android 7.0+; Mihon extensions need 9+                                                                                                        |
| iOS      | `.ipa`                       | iOS 16+, unsigned: sideload with AltStore, SideStore or Sideloadly. AltStore source: `https://yoru.kurodev.org/altstore.json`. See [iOS limits](#ios-limits) |
| Windows  | `windows-setup.exe`          | Windows 10/11, 64-bit                                                                                                                          |
| macOS    | `.dmg`                       | macOS 14+, not signed: first open with right click → Open                                                                                      |
| Linux    | `.AppImage` or `.rpm`        | 64-bit; the in-app WebView needs WebKitGTK 4.1                                                                                                 |

## Screenshots

| Home | Explore | Detail | Reader |
| ---- | ------- | ------ | ------ |
| <img src="screenshot/home.webp" width="200" alt="Home"> | <img src="screenshot/explore.webp" width="200" alt="Explore"> | <img src="screenshot/detail.webp" width="200" alt="Comic details"> | <img src="screenshot/reader.webp" width="200" alt="Reader"> |

| Library | Downloads | Page translation | Desktop |
| --------- | --------- | ---------------- | ------- |
| <img src="screenshot/bookmark.webp" width="200" alt="Library"> | <img src="screenshot/downloads.webp" width="200" alt="Downloads"> | <img src="screenshot/translate.webp" width="200" alt="A page translated in place"> | <img src="screenshot/desktop-reader.webp" width="200" alt="Desktop reader"> |

More in [`screenshot/`](screenshot).

## Features

- **Sources & extensions:** install sources from More → Sources → Extensions, with update badges, language picker and an 18+ filter. Mihon / Tachiyomi extensions work too on Android 9+ and desktop.
- **Browse:** Home (continue reading, new series, latest updates) and Explore (search with the source's filters).
- **Reader:** vertical strip or paged (RTL/LTR), zoom, auto-scroll, resumes where you stopped.
- **Page translation (optional):** on-device OCR, then translation by any OpenAI-compatible or local server (your own key), or offline with ML Kit. Whole-chapter runs, a per-comic glossary and custom lettering fonts.
- **Library:** bookmarks with categories and unread badges, history, background downloads, and local CBZ/ZIP/folder import.
- **Migration:** move comics between sources, or import from a Mihon backup (`.tachibk`) or a site's CSV export.
- **Sync & backup:** Google Drive sync in a hidden app folder (nothing goes through our servers), file backup and restore, light and dark themes.

## Extensions

Default repo: `https://yoru-ext.kurodev.org/index.json`. Public-source repo: `https://sofyan-rs.github.io/yoru-ext-public-source/index.json`. Add repos in More → Sources → Extensions → Extension repos, and only add ones you trust: extensions run code.

Mihon repos work too (paste `index.pb`, `index.min.json`, `repo.json` or the base URL); APKs only load when signed with the repo's key.

To write your own, start from [yoru-ext-public-source](https://github.com/sofyan-rs/yoru-ext-public-source).

### iOS limits

- Sideload only; with a free Apple ID, refresh every 7 days.
- No Mihon extensions (they are Android APKs).
- Updates go through AltStore / SideStore.
- iOS pauses downloads and refreshes in the background.
- DNS over HTTPS needs iOS 17+.

## Docs

- [Architecture](docs/ARCHITECTURE.md) · [Contributing](docs/CONTRIBUTION.md) (build from source) · [Link hosting](hosting/README.md)

## Credits

- [Mihon](https://github.com/mihonapp/mihon) (Apache 2.0): reference for features and behavior.
- [keiyoushi/extensions-source](https://github.com/keiyoushi/extensions-source) (Apache 2.0): reference for some extensions.
- [SCANCORE](https://github.com/medium-gh/scancore) (MIT): base of the Mihon extension host in `android/mihon`.

## Disclaimer

Yoru is not affiliated with any site it reads from and does not host or distribute comics. Like a browser, it only shows content those sites already make available. Copyright and DMCA requests go to the site owners.

## License

[GPL-3.0](LICENSE). `android/mihon` holds Apache 2.0 code from Mihon and MIT code from SCANCORE (`android/mihon/LICENSE-SCANCORE`). Extensions are a separate Apache 2.0 project. Fonts (Geist, Geist Mono, Doto: OFL 1.1) and Lucide icons (ISC) keep their licenses; comics in the app and screenshots belong to their publishers.

Found a bug or have an idea? [Open an issue](https://github.com/sofyan-rs/yoru-comic-app/issues/new).
