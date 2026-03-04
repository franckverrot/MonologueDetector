import Foundation
import Observation

@Observable
final class MonologueTracker {
    var threshold: TimeInterval = 30
    var gracePeriod: TimeInterval = 5

    private(set) var currentMonologueDuration: TimeInterval = 0
    private(set) var isMonologuing: Bool = false

    private var speakingStartDate: Date?
    private var accumulatedBeforeGrace: TimeInterval = 0
    private var graceTimer: Timer?
    private var displayTimer: Timer?

    func update(isSpeaking: Bool) {
        if isSpeaking {
            handleSpeechStart()
        } else {
            handleSpeechEnd()
        }
    }

    func reset() {
        graceTimer?.invalidate()
        graceTimer = nil
        displayTimer?.invalidate()
        displayTimer = nil
        speakingStartDate = nil
        accumulatedBeforeGrace = 0
        currentMonologueDuration = 0
        isMonologuing = false
    }

    // MARK: - Private

    private func handleSpeechStart() {
        graceTimer?.invalidate()
        graceTimer = nil

        if speakingStartDate == nil {
            speakingStartDate = Date()
        }

        startDisplayTimer()
    }

    private func handleSpeechEnd() {
        guard speakingStartDate != nil else { return }

        // Accumulate speaking time so far, then start grace period
        accumulatedBeforeGrace = totalSpeakingDuration
        speakingStartDate = nil
        stopDisplayTimer()

        graceTimer?.invalidate()
        graceTimer = Timer.scheduledTimer(withTimeInterval: gracePeriod, repeats: false) { [weak self] _ in
            self?.graceExpired()
        }
    }

    private func graceExpired() {
        graceTimer = nil
        accumulatedBeforeGrace = 0
        currentMonologueDuration = 0
        isMonologuing = false
    }

    private var totalSpeakingDuration: TimeInterval {
        let liveDuration = speakingStartDate.map { Date().timeIntervalSince($0) } ?? 0
        return accumulatedBeforeGrace + liveDuration
    }

    private func updateDuration() {
        currentMonologueDuration = totalSpeakingDuration
        isMonologuing = currentMonologueDuration >= threshold
    }

    private func startDisplayTimer() {
        guard displayTimer == nil else { return }
        updateDuration()
        displayTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            self?.updateDuration()
        }
    }

    private func stopDisplayTimer() {
        displayTimer?.invalidate()
        displayTimer = nil
        updateDuration()
    }
}
