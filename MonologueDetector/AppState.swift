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
}

@Observable
final class AppState {
    let audioCaptureManager = AudioCaptureManager()
    let vadProcessor = VADProcessor()
    let monologueTracker = MonologueTracker()

    private(set) var isMonitoring = false
    private(set) var errorMessage: String?

    private let defaults = UserDefaults.standard

    init() {
        let threshold = defaults.double(forKey: "monologueThreshold")
        monologueTracker.threshold = threshold > 0 ? threshold : 30
        let grace = defaults.double(forKey: "gracePeriod")
        monologueTracker.gracePeriod = grace > 0 ? grace : 5

        audioCaptureManager.onAudioChunk = { [weak self] chunk in
            guard let self else { return }
            Task {
                await self.vadProcessor.processAudioChunk(chunk)
                await MainActor.run {
                    self.monologueTracker.update(isSpeaking: self.vadProcessor.isSpeaking)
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
    }

    func persistSettings() {
        defaults.set(monologueTracker.threshold, forKey: "monologueThreshold")
        defaults.set(monologueTracker.gracePeriod, forKey: "gracePeriod")
    }

    // MARK: - Menu Bar Phase

    private(set) var blinkOn: Bool = true
    private var blinkTimer: Timer?

    var menuBarPhase: MenuBarPhase {
        guard isMonitoring else { return .inactive }
        guard vadProcessor.isSpeaking || monologueTracker.currentMonologueDuration > 0 else { return .idle }

        let progress = monologueTracker.threshold > 0
            ? monologueTracker.currentMonologueDuration / monologueTracker.threshold
            : 0

        switch progress {
        case ..<0.5: return .speaking
        case 0.5..<0.8: return .approaching
        case 0.8..<1.0: return .warning
        case 1.0..<2.0: return .monologuing
        default: return .critical
        }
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
