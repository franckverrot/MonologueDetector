import Testing
import Foundation
@testable import MonologueDetector

struct MonologueTrackerTests {

    @Test func continuousSpeechTriggersMonologue() async throws {
        let tracker = MonologueTracker()
        tracker.threshold = 1.0  // 1 second for fast tests
        tracker.gracePeriod = 0.5

        tracker.update(isSpeaking: true)
        #expect(!tracker.isMonologuing)

        // Wait past threshold
        try await Task.sleep(for: .seconds(1.1))
        #expect(tracker.isMonologuing)
        #expect(tracker.currentMonologueDuration >= 1.0)
    }

    @Test func briefPauseWithinGracePeriodDoesNotReset() async throws {
        let tracker = MonologueTracker()
        tracker.threshold = 1.0
        tracker.gracePeriod = 0.5

        // Speak for 0.6s
        tracker.update(isSpeaking: true)
        try await Task.sleep(for: .seconds(0.6))

        // Brief pause (< grace period)
        tracker.update(isSpeaking: false)
        try await Task.sleep(for: .seconds(0.2))

        // Resume speaking
        tracker.update(isSpeaking: true)
        try await Task.sleep(for: .seconds(0.5))

        // Total ~1.1s of speech with a 0.2s gap — should be monologuing
        #expect(tracker.isMonologuing)
    }

    @Test func longPauseResetsTimer() async throws {
        let tracker = MonologueTracker()
        tracker.threshold = 1.0
        tracker.gracePeriod = 0.3

        // Speak for 0.5s
        tracker.update(isSpeaking: true)
        try await Task.sleep(for: .seconds(0.5))

        // Long pause (> grace period)
        tracker.update(isSpeaking: false)
        try await Task.sleep(for: .seconds(0.5))

        // Timer should have reset
        #expect(!tracker.isMonologuing)
        #expect(tracker.currentMonologueDuration == 0)
    }

    @Test func resetClearsState() async throws {
        let tracker = MonologueTracker()
        tracker.threshold = 0.5
        tracker.gracePeriod = 0.3

        tracker.update(isSpeaking: true)
        try await Task.sleep(for: .seconds(0.6))
        #expect(tracker.isMonologuing)

        tracker.reset()
        #expect(!tracker.isMonologuing)
        #expect(tracker.currentMonologueDuration == 0)
    }

    @Test func multiSpeakerPausesMonologue() async throws {
        let tracker = MonologueTracker()
        tracker.threshold = 1.0
        tracker.gracePeriod = 0.5

        // Solo speaking for 0.6s
        tracker.update(isSpeaking: true, speakerCount: 1)
        try await Task.sleep(for: .seconds(0.6))
        #expect(tracker.currentMonologueDuration >= 0.5)

        // Multi-speaker detected — triggers grace period (same as a pause)
        tracker.update(isSpeaking: true, speakerCount: 2)
        // Duration should stop accumulating (speakingStartDate set to nil)
        let frozenDuration = tracker.currentMonologueDuration
        try await Task.sleep(for: .seconds(0.2))
        #expect(tracker.currentMonologueDuration <= frozenDuration + 0.05)
    }

    @Test func briefMultiSpeakerWithinGracePeriodContinues() async throws {
        let tracker = MonologueTracker()
        tracker.threshold = 1.0
        tracker.gracePeriod = 0.5

        // Solo speaking for 0.6s
        tracker.update(isSpeaking: true, speakerCount: 1)
        try await Task.sleep(for: .seconds(0.6))

        // Brief multi-speaker (< grace period)
        tracker.update(isSpeaking: true, speakerCount: 2)
        try await Task.sleep(for: .seconds(0.2))

        // Back to solo speaking
        tracker.update(isSpeaking: true, speakerCount: 1)
        try await Task.sleep(for: .seconds(0.5))

        // Total ~1.1s of solo speech with a 0.2s multi-speaker gap — should be monologuing
        #expect(tracker.isMonologuing)
    }

    @Test func sustainedMultiSpeakerResetsMonologue() async throws {
        let tracker = MonologueTracker()
        tracker.threshold = 1.0
        tracker.gracePeriod = 0.3

        // Solo speaking for 0.5s
        tracker.update(isSpeaking: true, speakerCount: 1)
        try await Task.sleep(for: .seconds(0.5))

        // Multi-speaker for longer than grace period
        tracker.update(isSpeaking: true, speakerCount: 2)
        try await Task.sleep(for: .seconds(0.5))

        // Grace expired — counter should have reset
        #expect(!tracker.isMonologuing)
        #expect(tracker.currentMonologueDuration == 0)
    }

    @Test func defaultValues() {
        let tracker = MonologueTracker()
        #expect(tracker.threshold == 15)
        #expect(tracker.gracePeriod == 3)
    }

    @Test func thresholdIsConfigurable() async throws {
        let tracker = MonologueTracker()
        tracker.threshold = 2.0
        tracker.gracePeriod = 0.3

        tracker.update(isSpeaking: true)
        try await Task.sleep(for: .seconds(1.0))

        // Under threshold — not monologuing yet
        #expect(!tracker.isMonologuing)
        #expect(tracker.currentMonologueDuration >= 0.9)
    }
}

struct MenuBarPhaseTests {

    @Test func menuBarPhaseInactive() {
        #expect(MenuBarPhase.from(isMonitoring: false, isSpeaking: false, progress: 0) == .inactive)
    }

    @Test func menuBarPhaseIdle() {
        #expect(MenuBarPhase.from(isMonitoring: true, isSpeaking: false, progress: 0) == .idle)
    }

    @Test func menuBarPhaseSpeaking() {
        #expect(MenuBarPhase.from(isMonitoring: true, isSpeaking: true, progress: 0.3) == .speaking)
    }

    @Test func menuBarPhaseApproaching() {
        #expect(MenuBarPhase.from(isMonitoring: true, isSpeaking: true, progress: 0.5) == .approaching)
    }

    @Test func menuBarPhaseWarning() {
        #expect(MenuBarPhase.from(isMonitoring: true, isSpeaking: true, progress: 0.8) == .warning)
    }

    @Test func menuBarPhaseMonologuing() {
        #expect(MenuBarPhase.from(isMonitoring: true, isSpeaking: true, progress: 1.0) == .monologuing)
    }

    @Test func menuBarPhaseCritical() {
        #expect(MenuBarPhase.from(isMonitoring: true, isSpeaking: true, progress: 2.0) == .critical)
    }
}

struct OverlayIntensityTests {

    @Test func overlayIntensityDisabled() {
        #expect(AppState.computeOverlayIntensity(enabled: false, progress: 1.0) == nil)
    }

    @Test func overlayIntensityBelowHalf() {
        #expect(AppState.computeOverlayIntensity(enabled: true, progress: 0.3) == nil)
    }

    @Test func overlayIntensityAtThreshold() {
        #expect(AppState.computeOverlayIntensity(enabled: true, progress: 1.0) == 1.0)
    }

    @Test func overlayIntensityMidRange() {
        #expect(AppState.computeOverlayIntensity(enabled: true, progress: 0.75) == 0.5)
    }
}
