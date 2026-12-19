# Sidewave • Phase 9 screen review

## What a listener can do

As a new listener, I want to choose artists and shows, see my picks on Home and start a mix that I can keep. While browsing, I want to skip a track, open the player or create a playlist without having to find my way back.

1. From **Get started**, take the tour and set a display name. Try an empty name, then enter a name to continue. The alternate account actions still lead to the existing account flows.
2. Search for artists, select at least three and pick a podcast. Check marks persist across searches. Clear a search with no results. Review or edit the picks before finishing. Skipping and reduced motion bypass the preparation animation.
3. Use **All**, **Music** and **Podcasts** on Home. A personalized first row, saved indicators, per-track actions and a horizontally scrolling mix shelf use the existing Sidewave catalog. Open a mix to play its ordered samples or save them as a playlist.
4. Swipe the mini player horizontally to change tracks or up to open Now Playing. Use **Premium** to see plan choices. **Create** offers a private playlist, shared playlist or clip. Shared playlists require sign-in.
5. Open a podcast episode and choose **More from this show**. Selecting a sibling episode replaces the current detail page. From a profile, open the two listener lists. **Following** now opens the correct tab even when only the URL query changes.

The theme uses local Inter type, near-black surfaces, green selected controls, lavender accents and common artwork for artist picks, tracks, mixes, playlist mosaics and podcast covers. See [artwork sources](artwork.md) for the demo material.

## What was checked

The [Sidewave index](screens.md) contains 12 sections of 12 states. The capture harness navigates the Flutter router and interacts with the widgets. It renders dialogs, empty and error states, selections and sheets as well as pages. Multiple rows can share a URL. The artist mix detail and quick-create shortcuts have separate interaction tests.

| Logical pixels | Indexed states | Distinct captures | Missing IDs |
| --- | ---: | ---: | ---: |
| 320 × 568 | 144 | 144 | 0 |
| 393 × 852 | 144 | 144 | 0 |
| 430 × 932 | 144 | 144 | 0 |

The 432 renders ran in Flutter widget tests at a pixel ratio of 1. The standalone Flutter suite passed 106 tests. Flutter analysis and the release web build passed. The capture runs are separate from the 106 tests. Two initially identical pairs led to fixes for the related episodes chooser and Followers versus Following. Matching the index and finding distinct PNGs verifies coverage and catches repeated images. It does not measure pixel similarity to reference designs.

## References and limits

- The [hosted Sidewave Figma file](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave) covers 01–10. The saved source and export include sections 11–12. Direct hosted inspection was limited to the opening frame by the Figma plan limit. The saved design sources and screen index supplied the remaining frame names and layouts.
- Visual references included the supplied Home image, 14 saved iOS references and 34 steps across [one Mobbin flow](https://mobbin.com/flows/9000ce52-fb97-4c05-b5b3-c34cde455142?tab=screens&utm_source=chatgpt&utm_medium=ai-assistant&utm_source_platform=mcp) and [a second flow](https://mobbin.com/flows/2ca9968b-a50d-4910-89e7-e894023d7d21?tab=screens&utm_source=chatgpt&utm_medium=ai-assistant&utm_source_platform=mcp). References can overlap. The original Spotify iOS Jan 2026.zip was unavailable. Its complete screen count, versions and pixel-level correspondence remain unverified.
- Sidewave retains its own branding, sample catalog, email sign-in, guest experience and service limits. No Spotify authentication, music library or full-track service was added. Capture fixtures use an in-memory guest profile, sample conversations, controlled playback state and a test receipt. The captures do not test service availability, transactions, real microphones or live audio.
- The private Floot screen review shows compressed captures from the 393 × 852 run. Use its search box, section selector, arrows, keyboard or swipe. Run the Flutter project for the interactive app. The other two sizes can be reproduced locally.
- Before iOS release, verify the notch and safe areas, keyboard, Dynamic Type, VoiceOver reading order, reduced motion, swipe conflicts, app resume and playback on physical devices. The [release checklist](release.md) covers service and signing checks. No signed iOS build or public deployment was performed.

## Reproduce the review

Run these commands in the extracted sidewave directory with Flutter 3.50.1 and Dart 3.14. See the README for running the development API. The interactive guest demo can run on Chrome with `flutter run -d chrome`.

```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
for size in 320x568 393x852 430x932; do
  width=${size%x*}
  flutter test --no-pub test/screen_review.dart --reporter expanded \
    --dart-define=WIDTH=$width --dart-define=HEIGHT=${size#*x} \
    --dart-define=CAPTURE=build/review/$width
done
dart run test/check_captures.dart
flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run
```

The workflow uses the same render and validation steps. The checker reads the IDs in docs/screens.md, checks each PNG header and compares hashes within each size. It fails on missing files, incorrect dimensions or identical captures. For instance, 02.01 is saved at `build/review/393/02.01.png`.

## Frame inventory

Each row lists the corresponding route or the parent route for a transient state. The last column gives the number of verified sizes. Use the frame ID to find the capture in Floot.


### 01 · Getting started

| ID | State | Route | Sizes |
| --- | --- | --- | ---: |
| 01.01 | Welcome | `/welcome` | 3/3 |
| 01.02 | Guided tour | `/tour` | 3/3 |
| 01.03 | Profile name | `/profile/start` | 3/3 |
| 01.04 | Name validation | `/profile/start` | 3/3 |
| 01.05 | Choose artists | `/setup` | 3/3 |
| 01.06 | Artist search | `/setup` | 3/3 |
| 01.07 | Artists selected | `/setup` | 3/3 |
| 01.08 | Choose podcasts | `/setup` | 3/3 |
| 01.09 | Podcasts selected | `/setup` | 3/3 |
| 01.10 | Preparing your mix | `/setup` | 3/3 |
| 01.11 | Setup complete | `/setup` | 3/3 |
| 01.12 | No artist matches | `/setup` | 3/3 |

### 02 · Home & music

| ID | State | Route | Sizes |
| --- | --- | --- | ---: |
| 02.01 | For you | `/home` | 3/3 |
| 02.02 | Music | `/home` | 3/3 |
| 02.03 | Podcasts | `/home` | 3/3 |
| 02.04 | Mini player | `/home` | 3/3 |
| 02.05 | Following | `/home/following` | 3/3 |
| 02.06 | Following • empty | `/home/following` | 3/3 |
| 02.07 | Release details | `/home/release/violet-skies` | 3/3 |
| 02.08 | Add to playlist | `/home/release/violet-skies` | 3/3 |
| 02.09 | Share release | `/home/release/violet-skies` | 3/3 |
| 02.10 | Artist profile | `/home/artist/nova-lane` | 3/3 |
| 02.11 | Share artist | `/home/artist/nova-lane` | 3/3 |
| 02.12 | Similar artists | `/home/artist/nova-lane/similar` | 3/3 |

### 03 · Search & discovery

| ID | State | Route | Sizes |
| --- | --- | --- | ---: |
| 03.01 | Search | `/search` | 3/3 |
| 03.02 | Artist directory | `/search/artists` | 3/3 |
| 03.03 | Podcast directory | `/search/podcasts` | 3/3 |
| 03.04 | Music results | `/search` | 3/3 |
| 03.05 | Podcasts & episodes | `/search` | 3/3 |
| 03.06 | Episodes only | `/search` | 3/3 |
| 03.07 | No matches | `/search` | 3/3 |
| 03.08 | Recent searches | `/search/recent` | 3/3 |
| 03.09 | Clear searches | `/search/recent` | 3/3 |
| 03.10 | Empty history | `/search/recent` | 3/3 |
| 03.11 | Artist filter | `/search/artists` | 3/3 |
| 03.12 | Podcast topic | `/search/podcasts` | 3/3 |

### 04 · Podcasts

| ID | State | Route | Sizes |
| --- | --- | --- | ---: |
| 04.01 | Podcast show | `/home/podcast/deep-cut` | 3/3 |
| 04.02 | About the show | `/home/podcast/deep-cut` | 3/3 |
| 04.03 | Similar shows | `/home/podcast/deep-cut` | 3/3 |
| 04.04 | Find an episode | `/home/podcast/deep-cut` | 3/3 |
| 04.05 | No episode matches | `/home/podcast/deep-cut` | 3/3 |
| 04.06 | Share show | `/home/podcast/deep-cut` | 3/3 |
| 04.07 | Episode details | `/home/podcast/deep-cut/episode/the-sound-of-an-empty-room` | 3/3 |
| 04.08 | Saved episode | `/home/podcast/deep-cut/episode/the-sound-of-an-empty-room` | 3/3 |
| 04.09 | Share episode | `/home/podcast/deep-cut/episode/the-sound-of-an-empty-room` | 3/3 |
| 04.10 | More from this show | `/home/podcast/deep-cut/episode/the-sound-of-an-empty-room` | 3/3 |
| 04.11 | Expanded notes | `/home/podcast/deep-cut` | 3/3 |
| 04.12 | Episode unavailable | `/home/podcast/deep-cut/episode/missing` | 3/3 |

### 05 · Library

| ID | State | Route | Sizes |
| --- | --- | --- | ---: |
| 05.01 | Library | `/library` | 3/3 |
| 05.02 | Empty library | `/library` | 3/3 |
| 05.03 | Saved releases | `/library/saved` | 3/3 |
| 05.04 | Sort saved releases | `/library/saved` | 3/3 |
| 05.05 | Followed artists | `/library/artists` | 3/3 |
| 05.06 | Followed podcasts | `/library/podcasts` | 3/3 |
| 05.07 | New episodes | `/library/podcasts/new-episodes` | 3/3 |
| 05.08 | Saved episodes | `/library/podcasts/saved-episodes` | 3/3 |
| 05.09 | Recently played | `/library/history` | 3/3 |
| 05.10 | Artists • empty | `/library/artists` | 3/3 |
| 05.11 | Saved episodes • empty | `/library/podcasts/saved-episodes` | 3/3 |
| 05.12 | Recently played • empty | `/library/history` | 3/3 |

### 06 · Playlists

| ID | State | Route | Sizes |
| --- | --- | --- | ---: |
| 06.01 | New playlist | `/library` | 3/3 |
| 06.02 | Empty playlist | `/library/playlist/empty` | 3/3 |
| 06.03 | Playlist details | `/library/playlist/demo` | 3/3 |
| 06.04 | Add samples | `/library/playlist/demo` | 3/3 |
| 06.05 | Saved samples | `/library/playlist/demo` | 3/3 |
| 06.06 | Review selection | `/library/playlist/demo` | 3/3 |
| 06.07 | Playlist options | `/library/playlist/demo` | 3/3 |
| 06.08 | Edit playlist | `/library/playlist/demo` | 3/3 |
| 06.09 | Find in playlist | `/library/playlist/demo/find` | 3/3 |
| 06.10 | Rename playlist | `/library/playlist/demo` | 3/3 |
| 06.11 | Sample options | `/library/playlist/demo` | 3/3 |
| 06.12 | Delete confirmation | `/library/playlist/demo` | 3/3 |

### 07 · Player & queue

| ID | State | Route | Sizes |
| --- | --- | --- | ---: |
| 07.01 | Now playing | `/now-playing` | 3/3 |
| 07.02 | Playback paused | `/now-playing` | 3/3 |
| 07.03 | Playback error | `/now-playing` | 3/3 |
| 07.04 | Nothing playing | `/now-playing` | 3/3 |
| 07.05 | Preview queue | `/now-playing/queue` | 3/3 |
| 07.06 | Start the queue | `/now-playing/queue` | 3/3 |
| 07.07 | Queue end | `/now-playing/queue` | 3/3 |
| 07.08 | Reorder queue | `/now-playing/queue/edit` | 3/3 |
| 07.09 | Playback speed | `/now-playing/speed` | 3/3 |
| 07.10 | Faster playback | `/now-playing/speed` | 3/3 |
| 07.11 | Sleep timer | `/now-playing/queue/sleep-timer` | 3/3 |
| 07.12 | Timer running | `/now-playing/queue/sleep-timer` | 3/3 |

### 08 · Genres & preferences

| ID | State | Route | Sizes |
| --- | --- | --- | ---: |
| 08.01 | Dream pop | `/search/genre/dream-pop` | 3/3 |
| 08.02 | Indie folk | `/search/genre/indie-folk` | 3/3 |
| 08.03 | Electronic | `/search/genre/electronic` | 3/3 |
| 08.04 | R&B | `/search/genre/r-b` | 3/3 |
| 08.05 | Hip-hop | `/search/genre/hip-hop` | 3/3 |
| 08.06 | Ambient | `/search/genre/ambient` | 3/3 |
| 08.07 | Alt rock | `/search/genre/alt-rock` | 3/3 |
| 08.08 | Jazz | `/search/genre/jazz` | 3/3 |
| 08.09 | Settings | `/settings` | 3/3 |
| 08.10 | Reduced motion | `/settings` | 3/3 |
| 08.11 | Edit profile | `/profile` | 3/3 |
| 08.12 | Invalid display name | `/profile` | 3/3 |

### 09 · Live events

| ID | State | Route | Sizes |
| --- | --- | --- | ---: |
| 09.01 | Live events | `/search/events` | 3/3 |
| 09.02 | Choose city | `/search/events` | 3/3 |
| 09.03 | February | `/search/events` | 3/3 |
| 09.04 | Following | `/search/events` | 3/3 |
| 09.05 | No shows nearby | `/search/events` | 3/3 |
| 09.06 | Event details | `/search/events/nova-echo` | 3/3 |
| 09.07 | Saved event | `/search/events/nova-echo` | 3/3 |
| 09.08 | Saved events | `/search/events/saved` | 3/3 |
| 09.09 | No saved events | `/search/events/saved` | 3/3 |
| 09.10 | Share event | `/search/events/nova-echo` | 3/3 |
| 09.11 | Artist tour dates | `/search/events/tour/nova-lane` | 3/3 |
| 09.12 | Venue | `/search/events/venue/echo` | 3/3 |

### 10 · People & conversation

| ID | State | Route | Sizes |
| --- | --- | --- | ---: |
| 10.01 | Inbox | `/home/messages` | 3/3 |
| 10.02 | Chat detail | `/chat` | 3/3 |
| 10.03 | Public profile | `/library/person` | 3/3 |
| 10.04 | Followers | `/library/listeners` | 3/3 |
| 10.05 | Following people | `/library/listeners?tab=following` | 3/3 |
| 10.06 | Invite collaborators | `/invite` | 3/3 |
| 10.07 | Comments | `/comments` | 3/3 |
| 10.08 | Upvoted comment | `/comments` | 3/3 |
| 10.09 | Report comment | `/comments` | 3/3 |
| 10.10 | Rate a show | `/rating` | 3/3 |
| 10.11 | Feedback | `/feedback` | 3/3 |
| 10.12 | Feedback received | `/feedback-received` | 3/3 |

### 11 · Account & listening

| ID | State | Route | Sizes |
| --- | --- | --- | ---: |
| 11.01 | Splash | `/splash` | 3/3 |
| 11.02 | Sign up | `/signup` | 3/3 |
| 11.03 | Plan comparison | `/plans` | 3/3 |
| 11.04 | Membership offer | `/plus` | 3/3 |
| 11.05 | Billing | `/membership` | 3/3 |
| 11.06 | Membership confirmed | `/confirmed` | 3/3 |
| 11.07 | Notifications | `/notifications` | 3/3 |
| 11.08 | Downloads | `/downloads` | 3/3 |
| 11.09 | Offline error | `/offline` | 3/3 |
| 11.10 | Listening dashboard | `/activity` | 3/3 |
| 11.11 | Listening goal | `/goal` | 3/3 |
| 11.12 | Widgets | `/widgets` | 3/3 |

### 12 · Creation & sharing

| ID | State | Route | Sizes |
| --- | --- | --- | ---: |
| 12.01 | Artist story | `/story` | 3/3 |
| 12.02 | Video player | `/video` | 3/3 |
| 12.03 | Scan code | `/scan` | 3/3 |
| 12.04 | Voice recorder | `/record` | 3/3 |
| 12.05 | Video recorder | `/video-recorder` | 3/3 |
| 12.06 | Trim recording | `/trim` | 3/3 |
| 12.07 | Filters & stickers | `/style` | 3/3 |
| 12.08 | Upload a clip | `/upload` | 3/3 |
| 12.09 | Discovery assistant | `/ask` | 3/3 |
| 12.10 | Concert calendar | `/calendar` | 3/3 |
| 12.11 | Listening devices | `/devices` | 3/3 |
| 12.12 | Listening session | `/session` | 3/3 |
