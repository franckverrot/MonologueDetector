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
