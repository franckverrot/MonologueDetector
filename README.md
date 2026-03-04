# MonologueDetector

A macOS menu bar app that monitors your microphone during meetings and alerts you when you've been talking too long. Runs entirely on-device using MLX for privacy.

## How It Works

MonologueDetector captures your microphone audio via `AVAudioEngine` (16kHz mono, 32ms chunks) and feeds it to a [Sortformer](https://huggingface.co/mlx-community/diar_streaming_sortformer_4spk-v2.1-fp16) speaker diarization model running on-device via MLX. The model detects when you're speaking, and a `MonologueTracker` accumulates continuous speaking duration. When it exceeds the threshold (default: 30 seconds), the menu bar icon changes and a visual warning appears.

**Smart pause handling:** Brief pauses (< 5 seconds) — like someone interjecting a quick "yeah" or "right" — don't reset the timer. Only a genuine conversational pause (someone else taking the floor) resets the monologue counter. Both the threshold and grace period are configurable via sliders in the popover.

## Architecture

```
AVAudioEngine (mic) → AudioCaptureManager → VADProcessor (Sortformer/MLX) → MonologueTracker → SwiftUI UI
```

| Component | File | Role |
|-----------|------|------|
| `AudioCaptureManager` | `Audio/AudioCaptureManager.swift` | Captures mic at 16kHz mono, converts to 32ms Float32 chunks |
| `VADProcessor` | `Detection/VADProcessor.swift` | Buffers 2s of audio, feeds to Sortformer via `feed()`, emits `isSpeaking` |
| `MonologueTracker` | `Detection/MonologueTracker.swift` | Tracks continuous speaking with grace period; fires `isMonologuing` |
| `AppState` | `AppState.swift` | Wires the pipeline together, persists settings via `UserDefaults` |
| `StatusBarView` | `Views/StatusBarView.swift` | Menu bar popover: status, toggle, settings, quit |
| `MonologueIndicator` | `Views/MonologueIndicator.swift` | Live timer + color-coded progress bar (green → yellow → red) |

## Menu Bar Icons

The menu bar icon changes color and symbol to communicate state at a glance:

| State | Color | Icon | Condition |
|-------|-------|------|-----------|
| Stopped | Gray | `mic.slash` | Not monitoring |
| Idle | Blue | `mic` | Monitoring, not speaking |
| Speaking | Green | `mic.fill` | Speaking, < 50% of threshold |
| Approaching | Yellow | `mic.fill` | Speaking, 50-80% of threshold |
| Warning | Orange | `mic.fill` | Speaking, 80-100% of threshold |
| Monologuing | Red | `mic.fill` | Exceeded threshold |
| Critical | Blinking red | `mic.fill` | Exceeded 2x threshold |

## First Run

On first launch, the app downloads the Sortformer model (~50MB) from [HuggingFace](https://huggingface.co/mlx-community/diar_streaming_sortformer_4spk-v2.1-fp16). This requires an internet connection. The model is cached locally for subsequent launches.

You will also be prompted to grant microphone access.

## Requirements

- macOS 14.0+ (Apple Silicon)
- Microphone access permission
- Internet connection (first run only, for model download)
- Xcode 16+ (for building)

## Building

```bash
# Build
xcodebuild -scheme MonologueDetector -configuration Debug

# Run from build output
open ~/Library/Developer/Xcode/DerivedData/MonologueDetector-*/Build/Products/Debug/MonologueDetector.app
```

## Running Tests

```bash
# All tests
xcodebuild test -scheme MonologueDetector -destination 'platform=macOS'

# Unit tests only
xcodebuild test -scheme MonologueDetector -destination 'platform=macOS' -only-testing:MonologueDetectorTests

# Single test
xcodebuild test -scheme MonologueDetector -destination 'platform=macOS' -only-testing:MonologueDetectorTests/MonologueTrackerTests/continuousSpeechTriggersMonologue
```

## Entitlements

- `com.apple.security.app-sandbox` — App Sandbox
- `com.apple.security.device.audio-input` — Microphone access
- `com.apple.security.network.client` — Outbound network (for model download)

## Dependencies

- [`mlx-audio-swift`](https://github.com/Blaizzy/mlx-audio-swift) — `MLXAudioVAD` module providing Sortformer diarization model running on MLX
