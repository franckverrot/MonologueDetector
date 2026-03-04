import AppKit
import Foundation
import Observation
import SwiftUI

enum MenuBarPhase {
    case inactive, idle, speaking, approaching, warning, monologuing, critical

    var color: NSColor {
        switch self {
        case .inactive: return .systemGray
        case .idle: return .systemBlue
        case .speaking: return .systemGreen
        case .approaching: return .systemYellow
        case .warning: return .systemOrange
        case .monologuing: return .systemRed
        case .critical: return .systemRed
        }
    }

    var swiftUIColor: Color {
        switch self {
        case .inactive: return .secondary
        case .idle: return .blue
        case .speaking: return .green
        case .approaching: return .yellow
        case .warning: return .orange
        case .monologuing: return .red
        case .critical: return .red
        }
    }

    var symbolName: String {
        switch self {
        case .inactive: return "mic.slash"
        case .idle: return "mic"
        default: return "mic.fill"
        }
    }

    static func from(isMonitoring: Bool, isSpeaking: Bool, progress: Double) -> MenuBarPhase {
        guard isMonitoring else { return .inactive }
        guard isSpeaking else { return .idle }
        switch progress {
        case ..<0.5: return .speaking
        case 0.5..<0.8: return .approaching
        case 0.8..<1.0: return .warning
        case 1.0..<2.0: return .monologuing
        default: return .critical
        }
    }
}

@Observable
final class AppState {
    let audioCaptureManager = AudioCaptureManager()
    let vadProcessor = VADProcessor()
    let monologueTracker = MonologueTracker()
    let overlayController = OverlayWindowController()

    private(set) var isMonitoring = false
    private(set) var errorMessage: String?

    var overlayEnabled: Bool {
        get { !defaults.bool(forKey: "overlayDisabled") }
        set {
            defaults.set(!newValue, forKey: "overlayDisabled")
            if !newValue { overlayController.intensity = nil }
        }
    }

    private let defaults = UserDefaults.standard

    init() {
        let threshold = defaults.double(forKey: "monologueThreshold")
        monologueTracker.threshold = threshold > 0 ? threshold : MonologueTracker.defaultThreshold
        let grace = defaults.double(forKey: "gracePeriod")
        monologueTracker.gracePeriod = grace > 0 ? grace : MonologueTracker.defaultGracePeriod

        audioCaptureManager.onAudioChunk = { [weak self] chunk in
            guard let self else { return }
            Task {
                await self.vadProcessor.processAudioChunk(chunk)
                await MainActor.run {
                    self.monologueTracker.update(
                        isSpeaking: self.vadProcessor.isSpeaking,
                        speakerCount: self.vadProcessor.activeSpeakerCount
                    )
                }
            }
        }
    }

    func startMonitoring() {
        errorMessage = nil

        Task {
            if !vadProcessor.isModelLoaded {
                await vadProcessor.loadModel()
                if let error = vadProcessor.loadError {
                    await MainActor.run {
                        self.errorMessage = "Model load failed: \(error)"
                    }
                    return
                }
            }

            await MainActor.run {
                do {
                    try audioCaptureManager.start()
                    isMonitoring = true
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    func stopMonitoring() {
        audioCaptureManager.stop()
        monologueTracker.reset()
        vadProcessor.reset()
        isMonitoring = false
        overlayController.intensity = nil
    }

    func persistSettings() {
        defaults.set(monologueTracker.threshold, forKey: "monologueThreshold")
        defaults.set(monologueTracker.gracePeriod, forKey: "gracePeriod")
    }

    // MARK: - Overlay

    static func computeOverlayIntensity(enabled: Bool, progress: Double) -> Double? {
        guard enabled else { return nil }
        guard progress >= 0.5 else { return nil }
        return min(1.0, (progress - 0.5) / 0.5)
    }

    var overlayIntensity: Double? {
        let progress = monologueTracker.threshold > 0
            ? monologueTracker.currentMonologueDuration / monologueTracker.threshold
            : 0
        return Self.computeOverlayIntensity(enabled: overlayEnabled, progress: progress)
    }

    func updateOverlay() {
        overlayController.intensity = overlayIntensity
    }

    // MARK: - Menu Bar Phase

    private(set) var blinkOn: Bool = true
    private var blinkTimer: Timer?

    var menuBarPhase: MenuBarPhase {
        let progress = monologueTracker.threshold > 0
            ? monologueTracker.currentMonologueDuration / monologueTracker.threshold
            : 0
        return MenuBarPhase.from(
            isMonitoring: isMonitoring,
            isSpeaking: vadProcessor.isSpeaking || monologueTracker.currentMonologueDuration > 0,
            progress: progress
        )
    }

    func updateBlinkTimer() {
        let phase = menuBarPhase
        if phase == .critical {
            guard blinkTimer == nil else { return }
            blinkTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
                self?.blinkOn.toggle()
            }
        } else {
            blinkTimer?.invalidate()
            blinkTimer = nil
            if !blinkOn { blinkOn = true }
        }
    }
}
