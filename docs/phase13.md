# Phase 13 · Search and discovery

## Listener stories

- I can type part of a song or artist name and complete it in one tap. Accents, capitalization, repeated spaces and word order do not get in the way.
- I can narrow results to tracks, artists, albums, playlists, podcasts or episodes. I can open an item and come back to the same search.
- I can play a track from its top result, save it, discover moods that include it and keep a mood mix as a separate playlist.
- I can revisit searches, remove individual entries, pause saving or clear my history.
- I can see tracks other listeners have been finding. I decide whether my own selections contribute.

## Walkthrough

1. Open Search. Try **Focus**, **Unwind**, **Energy** and **Late night**. The samples in each mix follow a curated genre order. Press play to start the mix, or use the plus icon to save an editable playlist.
2. Enter **gla**. Select **Glass Hours** from the suggestions. Play or save the top result. Try the Tracks and Albums filters. The eight demo releases are singles. The album view also groups multi-track releases by album ID and track number.
3. Search for **mare sol** or **sol mare** to find Maré Sol. Type **lena vale** to try the podcast and episode filters. Create a playlist in Library and find it by name in Search.
4. Select the history icon. Replay a term, remove an entry or clear all after confirmation. With **Pause search history** enabled, you can still use Search and see your existing terms.
5. Signed-in listeners can enable **Contribute to trending searches** in Recent searches. Pull down on Search to refresh the current results or trends.

## Ranking and privacy

The Flutter app matches every query word against local catalog metadata, and consults the catalog endpoint after a 240 ms delay when online. Exact and prefix matches take priority. Follows, saves and recent listening from Phase 12 break relevance ties. Hidden recommendations stay out of the suggested searches. You can still find a specific hidden track by typing its name.

The last twelve distinct queries are kept locally for a guest and in the current session for a signed-in account. Query text is sent to the catalog endpoint for online lookup. The app does not store that text in the account library or include it in trends. The pause preference syncs with a signed-in account.

Trend participation is off by default. Opening a matching track or single, or playing a top result, can contribute its public track ID and time when enabled. The private listener document holds at most twelve distinct selections. The trend calculation uses the last seven days and requires three different participating accounts per published track. The endpoint returns up to eight ranked IDs. Turning off participation removes the contributed selections on sync. Pausing prevents further contributions. Clearing recent searches also clears the current selections. Individual history removal affects the local term only.

Until enough eligible activity exists, Search shows **Suggested searches** based on available artists. Review frame 14.01 uses fixture data to demonstrate trends. The private Floot guest preview uses the eight samples, example playlists and its own browser history. The Flutter project includes account preferences, real trend aggregation and podcast search.

## Database

Development startup applies `backend/postgres/009_search.sql`. The migration creates a PostgreSQL trigram index over normalized public catalog metadata. Track, album and artist edits update the index. With a separate PostgreSQL instance, enable `pg_trgm` and apply the migration after the existing schema. Back up the database before migrating. The query planner can choose a sequential scan for a small catalog or a very short term.

## Checks

Use the main README to install dependencies, build Flutter web and start the development API. From the app root run `flutter analyze`, `flutter test` and `bash test/review.sh`. Run `npm run check` and `npm test` from the backend directory. The visual check covers 155 states in five configurations with regular and enlarged text. Frames 14.01–14.07 cover trends, the Focus mix, predictive search, albums, playlists and paused history.

With Playwright and Chromium available, serve the extracted app root on loopback using `python3 -m http.server 8957 --bind 127.0.0.1`. In another terminal, run `node test/browser/search.cjs`. PORT selects the Flutter development server and DEMO_PORT selects the companion server. Set CHROMIUM_PATH if using a system browser. SKIP_DEMO=1 or SKIP_FLUTTER=1 runs one surface.

The browser check exercises the catalog request, text completion, playback, mood queue order, accent handling, album and playlist filtering, history removal, persistence and clearing. Physical iPhone, VoiceOver, production-scale search latency and live deployment remain open.
