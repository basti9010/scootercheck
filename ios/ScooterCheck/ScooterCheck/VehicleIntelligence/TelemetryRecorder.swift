import Foundation

struct TelemetryRecordedSample: Equatable, Sendable, Identifiable {
    var id: UUID = UUID()
    var capturedAt: Date
    var snapshot: LiveTelemetrySnapshot?
    var gapAfterPrevious: Bool
    var isConnectionGapMarker: Bool
    var note: String?
}

struct TelemetryRecordingSession: Equatable, Sendable, Identifiable {
    var id: UUID = UUID()
    var startedAt: Date
    var endedAt: Date?
    var samples: [TelemetryRecordedSample]
    var notes: [String]
}

/// Records live telemetry samples with honest gap markers — never fabricates fills.
@MainActor
final class TelemetryRecorder: ObservableObject {
    static let defaultGapThreshold: TimeInterval = 3.0
    static let defaultSampleLimit = 2_000

    @Published private(set) var isRecording = false
    @Published private(set) var activeSession: TelemetryRecordingSession?
    @Published private(set) var archivedSessions: [TelemetryRecordingSession] = []
    @Published private(set) var sampleCount = 0
    @Published private(set) var gapCount = 0

    var gapThreshold: TimeInterval = TelemetryRecorder.defaultGapThreshold
    var sampleLimit: Int = TelemetryRecorder.defaultSampleLimit

    func start(at: Date = Date()) {
        guard !isRecording else { return }
        isRecording = true
        sampleCount = 0
        gapCount = 0
        activeSession = TelemetryRecordingSession(
            startedAt: at,
            endedAt: nil,
            samples: [],
            notes: []
        )
    }

    func stop(at: Date = Date()) {
        guard isRecording, var session = activeSession else { return }
        session.endedAt = at
        archivedSessions.insert(session, at: 0)
        activeSession = nil
        isRecording = false
    }

    func ingest(_ snap: LiveTelemetrySnapshot, at: Date = Date()) {
        guard isRecording, var session = activeSession else { return }

        var gap = false
        if let last = session.samples.last(where: { !$0.isConnectionGapMarker }) {
            let delta = at.timeIntervalSince(last.capturedAt)
            if delta > gapThreshold {
                gap = true
                gapCount += 1
            }
        }

        let sample = TelemetryRecordedSample(
            capturedAt: at,
            snapshot: snap,
            gapAfterPrevious: gap,
            isConnectionGapMarker: false,
            note: gap ? "Lücke > \(Int(gapThreshold))s — keine Interpolation" : nil
        )
        session.samples.append(sample)
        sampleCount += 1
        activeSession = session

        if sampleCount >= sampleLimit {
            session.notes.append("Sample-Limit \(sampleLimit) erreicht — Aufzeichnung gestoppt")
            activeSession = session
            stop(at: at)
        }
    }

    /// Inserts an empty stale gap marker — no speed/V/I invention.
    func markConnectionGap(at: Date = Date(), note: String = "Verbindungsunterbrechung") {
        guard isRecording, var session = activeSession else { return }
        let marker = TelemetryRecordedSample(
            capturedAt: at,
            snapshot: nil,
            gapAfterPrevious: true,
            isConnectionGapMarker: true,
            note: note
        )
        session.samples.append(marker)
        session.notes.append(note)
        gapCount += 1
        activeSession = session
    }
}
