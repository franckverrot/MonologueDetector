# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

MonologueDetector is a macOS menu bar app that alerts you when you've been talking too long in meetings. It captures microphone audio, runs on-device Sortformer speaker diarization via MLX, and shows a visual indicator when continuous speaking exceeds a threshold.

- **Bundle ID**: `us.verrot.MonologueDetector`
- **Platform**: macOS 14+ (Apple Silicon)
- **Key dependency**: `mlx-audio-swift` (`MLXAudioVAD` module) — Sortformer model via MLX
- **Model**: `mlx-community/diar_streaming_sortformer_4spk-v2.1-fp16` (downloaded from HuggingFace on first run)

## Build & Test Commands

```bash
# Build (requires Metal Toolchain — install with: xcodebuild -downloadComponent MetalToolchain)
xcodebuild -scheme MonologueDetector -configuration Debug

# Run the app
open ~/Library/Developer/Xcode/DerivedData/MonologueDetector-*/Build/Products/Debug/MonologueDetector.app

# Run all tests
xcodebuild test -scheme MonologueDetector -destination 'platform=macOS'

# Run only unit tests
xcodebuild test -scheme MonologueDetector -destination 'platform=macOS' -only-testing:MonologueDetectorTests

# Run a single test
xcodebuild test -scheme MonologueDetector -destination 'platform=macOS' -only-testing:MonologueDetectorTests/MonologueTrackerTests/continuousSpeechTriggersMonologue
```

## Architecture

Pipeline: `AVAudioEngine → AudioCaptureManager → VADProcessor (Sortformer/MLX) → MonologueTracker → SwiftUI UI`

- **Entry point**: `MonologueDetectorApp.swift` — menu bar app using `MenuBarExtra`, no dock icon (`LSUIElement`)
- **State**: `AppState.swift` — wires AudioCaptureManager → VADProcessor → MonologueTracker, persists settings via `UserDefaults`
- **Audio capture**: `Audio/AudioCaptureManager.swift` — wraps `AVAudioEngine`, converts to 16kHz mono, emits 32ms (512-sample) Float32 chunks
- **VAD**: `Detection/VADProcessor.swift` — buffers 2s of audio, feeds to Sortformer `feed()` streaming API, emits `isSpeaking`
- **Monologue tracking**: `Detection/MonologueTracker.swift` — tracks continuous speaking with configurable grace period (brief pauses don't reset)
- **Views**: `Views/` — `StatusBarView` (popover), `MonologueIndicator` (timer + progress bar), `SettingsView` (threshold/grace sliders)
- **Unit tests**: `MonologueDetectorTests/` — 5 tests for MonologueTracker using Swift Testing (`@Test`, `#expect`)

## Entitlements

`MonologueDetector.entitlements`: sandbox + audio-input + network.client (for HuggingFace model download)
