import AVFoundation
import Observation

@Observable
final class AudioCaptureManager: @unchecked Sendable {
    private(set) var isCapturing = false
    private(set) var currentLevel: Float = 0

    private let audioEngine = AVAudioEngine()
    private let targetSampleRate: Double = 16000
    private let chunkSize: AVAudioFrameCount = 512 // ~32ms at 16kHz

    var onAudioChunk: (([Float]) -> Void)?

    func start() throws {
        guard !isCapturing else { return }

        let inputNode = audioEngine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)

        guard inputFormat.sampleRate > 0 else {
            throw AudioCaptureError.noInputDevice
        }

        guard let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: targetSampleRate,
            channels: 1,
            interleaved: false
        ) else {
            throw AudioCaptureError.formatError
        }

        guard let converter = AVAudioConverter(from: inputFormat, to: targetFormat) else {
            throw AudioCaptureError.converterError
        }

        var residualBuffer = [Float]()

        inputNode.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { [weak self] buffer, _ in
            guard let self else { return }

            let convertedBuffer = self.convert(buffer: buffer, using: converter, outputFormat: targetFormat)
            guard !convertedBuffer.isEmpty else { return }

            residualBuffer.append(contentsOf: convertedBuffer)

            while residualBuffer.count >= Int(self.chunkSize) {
                let chunk = Array(residualBuffer.prefix(Int(self.chunkSize)))
                residualBuffer.removeFirst(Int(self.chunkSize))

                let rms = sqrt(chunk.reduce(0) { $0 + $1 * $1 } / Float(chunk.count))
                Task { @MainActor in
                    self.currentLevel = rms
                }

                self.onAudioChunk?(chunk)
            }
        }

        audioEngine.prepare()
        try audioEngine.start()
        isCapturing = true
    }

    func stop() {
        guard isCapturing else { return }
        audioEngine.inputNode.removeTap(onBus: 0)
        audioEngine.stop()
        isCapturing = false
        currentLevel = 0
    }

    private func convert(
        buffer: AVAudioPCMBuffer,
        using converter: AVAudioConverter,
        outputFormat: AVAudioFormat
    ) -> [Float] {
        let ratio = outputFormat.sampleRate / buffer.format.sampleRate
        let outputFrameCount = AVAudioFrameCount(Double(buffer.frameLength) * ratio)
        guard let outputBuffer = AVAudioPCMBuffer(pcmFormat: outputFormat, frameCapacity: outputFrameCount) else {
            return []
        }

        var error: NSError?
        var hasData = true
        converter.convert(to: outputBuffer, error: &error) { _, outStatus in
            if hasData {
                hasData = false
                outStatus.pointee = .haveData
                return buffer
            }
            outStatus.pointee = .noDataNow
            return nil
        }

        if error != nil { return [] }

        guard let channelData = outputBuffer.floatChannelData else { return [] }
        return Array(UnsafeBufferPointer(start: channelData[0], count: Int(outputBuffer.frameLength)))
    }
}

enum AudioCaptureError: Error, LocalizedError {
    case noInputDevice
    case formatError
    case converterError

    var errorDescription: String? {
        switch self {
        case .noInputDevice: "No audio input device found"
        case .formatError: "Could not create target audio format"
        case .converterError: "Could not create audio converter"
        }
    }
}
