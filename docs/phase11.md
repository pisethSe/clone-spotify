# Phase 11 · iPhone layout and accessibility

## Listener stories

- I can read my music app at a larger text size and still find playback, shuffle and repeat controls.
- I can search for an artist, dismiss the keyboard, select results and finish setup on a small screen.
- I can use assistive technology to identify playback controls and understand which artist is selected.
- When I reduce motion, selecting covers and completing setup respects my preference.

## Changes

The artwork on Now Playing now leaves space for playback controls on short screens. The compact player prioritizes song names and artist names. The progress slider announces position and duration. The mini player exposes a named action to open Now Playing. Its decorative progress line no longer turns that action into a progress indicator in the accessibility tree.

Search keeps its focused field when the keyboard appears. On short screens and at very large text sizes, headings, choices and the setup footer share one scroll view. The sleep timer grows to fit its countdown. Home adjusts spacing in the podcast shelf. The screen review now supports explicit text scaling and simulated safe areas.

## Results

| Logical pixels | Text size | Top / bottom inset | Distinct screens |
| --- | --- | --- | ---: |
| 320 × 568 | 100% | 0 / 0 | 144 |
| 393 × 852 | 100% | 0 / 0 | 144 |
| 430 × 932 | 100% | 0 / 0 | 144 |
| 320 × 568 | 175% | 20 / 0 | 144 |
| 393 × 852 | 200% | 59 / 34 | 144 |

Five capture runs covered 720 states across the 144-entry Sidewave index, including dialogs, selections, empty screens and errors. Each set passed ID, image size and duplicate checks. The first compact run caught a hidden play button because playing and paused produced identical images. The large-text runs caught clipping in the timer and Home shelf.

Flutter analysis, 123 Flutter tests, the release web build, the compiled browser playback scenario, TypeScript checks and 55 API tests passed locally. The accessibility tests check focus and text entry at two sizes, semantic selection state, reduced motion, visible controls, named tap targets and the iOS tap size guideline on Home and Now Playing. The capture matrix runs separately.

## Run the checks

The project README covers SDK and API setup. From the Flutter project directory, run the following in a shell with Bash.

```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
bash test/review.sh
```

The capture job writes PNGs to `build/review`. The file names use IDs from [the screen index](screens.md). See [the playback guide](phase10.md) for the live audio test.

## Remaining iOS checks

These are Flutter widget tests with controlled fixtures and simulated display metrics. Real Dynamic Type settings can use non-linear scaling. Confirm the reading order in VoiceOver, swipe navigation, hardware controls, audio interruptions, keyboard, screen rotation and actual notch and home indicator insets on an iPhone. No iOS signing, device run or production release was performed. The January 2026 Spotify archive remains unavailable for a frame-by-frame visual match.

## Sample comparisons

For each pair, the left capture uses the default text size. The right uses enlarged text and safe-area insets. These are Flutter captures with a sample library and simulated playback position.

### 01.05 · Choose artists

| Default | Enlarged |
| --- | --- |
| ![Choose artists, 320 at 100%](player/01.05-320.webp) | ![Choose artists, 320 at 175%](player/01.05-320-175.webp) |
| ![Choose artists, 393 at 100%](player/01.05-393.webp) | ![Choose artists, 393 at 200%](player/01.05-393-200.webp) |

### 02.04 · Mini player

| Default | Enlarged |
| --- | --- |
| ![Mini player, 320 at 100%](player/02.04-320.webp) | ![Mini player, 320 at 175%](player/02.04-320-175.webp) |
| ![Mini player, 393 at 100%](player/02.04-393.webp) | ![Mini player, 393 at 200%](player/02.04-393-200.webp) |

### 04.10 · More episodes

| Default | Enlarged |
| --- | --- |
| ![More episodes, 320 at 100%](player/04.10-320.webp) | ![More episodes, 320 at 175%](player/04.10-320-175.webp) |
| ![More episodes, 393 at 100%](player/04.10-393.webp) | ![More episodes, 393 at 200%](player/04.10-393-200.webp) |

### 07.01 · Now playing

| Default | Enlarged |
| --- | --- |
| ![Now playing, 320 at 100%](player/07.01-320.webp) | ![Now playing, 320 at 175%](player/07.01-320-175.webp) |
| ![Now playing, 393 at 100%](player/07.01-393.webp) | ![Now playing, 393 at 200%](player/07.01-393-200.webp) |

### 07.05 · Queue

| Default | Enlarged |
| --- | --- |
| ![Queue, 320 at 100%](player/07.05-320.webp) | ![Queue, 320 at 175%](player/07.05-320-175.webp) |
| ![Queue, 393 at 100%](player/07.05-393.webp) | ![Queue, 393 at 200%](player/07.05-393-200.webp) |

### 07.12 · Sleep timer

| Default | Enlarged |
| --- | --- |
| ![Sleep timer, 320 at 100%](player/07.12-320.webp) | ![Sleep timer, 320 at 175%](player/07.12-320-175.webp) |
| ![Sleep timer, 393 at 100%](player/07.12-393.webp) | ![Sleep timer, 393 at 200%](player/07.12-393-200.webp) |
