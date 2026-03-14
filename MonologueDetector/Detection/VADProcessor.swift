import Foundation
import Observation
@preconcurrency import MLX
import MLXAudioVAD
import HuggingFace

@Observable
final class VADProcessor: @unchecked Sendable {
    private(set) var isSpeaking = false
    private(set) var activeSpeakerCount: Int = 0
    private(set) var isModelLoaded = false
    private(set) var isLoading = false
    private(set) var loadError: String?
    private(set) var downloadProgress: Double?

    private var model: SortformerModel?
    private var streamingState: StreamingState?
    private var audioBuffer = [Float]()
    private let sampleRate = 16000
    private let chunkDuration: Double = 2.0 // seconds of audio per model inference
    private var chunkSamples: Int { Int(chunkDuration * Double(sampleRate)) }

    static let modelID = "mlx-community/diar_streaming_sortformer_4spk-v2.1-fp16"

    func loadModel() async {
        guard !isLoading, !isModelLoaded else { return }
        isLoading = true
        loadError = nil

        do {
            try await downloadModelIfNeeded()
            let loaded = try await SortformerModel.fromPretrained(Self.modelID)
            model = loaded
            streamingState = loaded.initStreamingState()
            isModelLoaded = true
        } catch {
            loadError = error.localizedDescription
        }

        isLoading = false
    }

    private func downloadModelIfNeeded() async throws {
        let client = HubClient()
        let repoID: Repo.ID = "\(Self.modelID)"

        // Check if already cached by attempting local-only resolution
        if let _ = try? await client.downloadSnapshot(
            of: repoID,
            matching: ["*.safetensors", "*.json", "*.txt"],
            localFilesOnly: true
        ) {
            return
        }

        // Download with progress
        await MainActor.run { self.downloadProgress = 0.0 }

        _ = try await client.downloadSnapshot(
            of: repoID,
            matching: ["*.safetensors", "*.json", "*.txt"],
            progressHandler: { @MainActor progress in
                self.downloadProgress = progress.fractionCompleted
            }
        )

        await MainActor.run { self.downloadProgress = nil }
    }

    func processAudioChunk(_ samples: [Float]) async {
        audioBuffer.append(contentsOf: samples)

        guard audioBuffer.count >= chunkSamples else { return }

        let chunk = Array(audioBuffer.prefix(chunkSamples))
        audioBuffer.removeFirst(chunkSamples)

        guard let model, let state = streamingState else { return }

        do {
            let audioArray = MLXArray(chunk)
            let (result, newState) = try await model.feed(
                chunk: audioArray,
                state: state,
                sampleRate: sampleRate,
                threshold: 0.5
            )
            streamingState = newState

            let speaking = !result.segments.isEmpty
            let speakerCount = Set(result.segments.map { $0.speaker }).count
            await MainActor.run {
                self.isSpeaking = speaking
                self.activeSpeakerCount = speakerCount
            }
        } catch {
            // Silently continue — transient inference errors shouldn't crash the app
        }
    }

    func reset() {
        audioBuffer.removeAll()
        if let model {
            streamingState = model.initStreamingState()
        }
        isSpeaking = false
        activeSpeakerCount = 0
    }
}
