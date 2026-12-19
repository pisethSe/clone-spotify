# Sidewave · Spotify clone for iOS and web

Sidewave is a personal music app built with Flutter. Browse artists, shuffle a mix, save songs to a playlist and pick up where you left off. Guest mode keeps your library on your device. Sign in to sync it with the included TypeScript API and PostgreSQL database.

| Home | On rotation | Now Playing |
| :---: | :---: | :---: |
| <img src="docs/screenshots/home.png" width="245" alt="Home with artist picks and a Daily Mix"> | <img src="docs/screenshots/rotation.png" width="245" alt="Song list with shuffle and a mini player"> | <img src="docs/screenshots/shuffle.png" width="245" alt="Now Playing with artwork, playback controls and an Apple Music link"> |

## Try the music

Open **Home → On rotation** and tap the green shuffle button. Tap a cover to start with a particular song. Long-press a cover to open its release, or use the three dots on a track to save it or play it next.

- **60 streaming previews** from The Weeknd, Justin Bieber, Cigarettes After Sex, Billie Eilish, The Neighbourhood, SZA, Lana Del Rey, Bruno Mars, Joji, Dua Lipa, Arctic Monkeys and Frank Ocean.
- **24 bundled tracks** for offline playback, plus podcast and audiobook samples.
- **Personalized listening** with Daily Mix, artist radio, listening history and smart playlists.
- **Shared listening** with collaborative playlists, listening rooms and messages between accounts.

Apple supplies the streaming previews through iTunes. Each plays for about 30 seconds and requires internet access. Select **Full song on Apple Music** to open the track there. Full playback depends on your account and region. Sidewave is an independent personal project with no affiliation with Spotify or Apple.

## Run locally

Use Flutter 3.50.1 with Dart 3.14, Node.js 22 or 24, npm, FFmpeg and ffprobe. Media processing and tests use libmp3lame, libx264, AAC and libvpx.

```sh
git clone https://github.com/pisethSe/clone-spotify.git
cd clone-spotify
flutter pub get --enforce-lockfile
flutter build web --no-web-resources-cdn
cd backend
npm ci
npm start
```

Open [localhost:8080](http://localhost:8080). The development server serves the web app and API on the same origin. It initializes an embedded PostgreSQL database with PGlite in `backend/.data/`. Keep that directory private. You can try guest playback without a Spotify account or API key.

### Run on iOS

On a Mac with Xcode and the Flutter iOS toolchain installed, start an iPhone simulator. Leave the backend running and open a second terminal in the project root.

```sh
flutter devices
flutter run -d <simulator-id>
```

Replace `<simulator-id>` with the ID from `flutter devices`. The simulator uses the local API at `http://127.0.0.1:8080`. For a physical iPhone, configure signing in Xcode and pass a reachable HTTPS backend with `--dart-define=SIDEWAVE_API=https://your-domain.example`. See the [iOS and release checklist](docs/release.md) for device tests and optional service configuration.

## Run the checks

From the project root, after installing dependencies, run

```sh
flutter analyze --no-pub
flutter test --no-pub
cd backend
npm run check
npm test
```

For a live playback check, start the local server and run `node test/browser/music_previews.cjs` from the project root with Playwright and Chromium installed. This check needs access to Apple's media servers. The [GitHub Actions workflow](.github/workflows/verify.yml) also checks screen layouts and builds web and unsigned iOS releases.

## Project guide

| Directory | What it contains |
| --- | --- |
| [lib](lib/) | Flutter features, Riverpod state, go_router navigation and the audio player |
| [ios](ios/) and [web](web/) | iOS and web platform integration |
| [backend](backend/README.md) | Node.js API, PGlite setup, schema migrations and server tests |
| [assets](assets/) | Shared music catalog, local samples, artwork and fonts |
| [test](test/) | Flutter tests, browser checks and screen captures |
| [floot](floot/README.md) | Separate companion previews |

[Feature walkthroughs](docs/guide.md) · [Player controls](docs/personal-player.md) · [Screen index](docs/screens.md) · [Artwork and fonts](docs/artwork.md) · [Roadmap](docs/roadmap.md)
