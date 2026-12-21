import CoreGraphics
import Foundation
import Vision

/// Optional Vision document structure pass before Foundation Models / OCR.
/// Verified API *names*: `DetectDocumentSegmentationRequest` (iOS 18+),
/// `RecognizeDocumentsRequest` (iOS 26+) — Apple Vision docs / WWDC25-272.
/// Nested property shapes (`.text.lines`, `.transcript`) may differ slightly by SDK;
/// this helper best-efforts and never fails the scan pipeline.
enum VisionDocumentPreRead {
    struct Result: Sendable {
        /// Flattened transcript lines from document structure when available.
        var structuredLines: [String]
        var didSegmentDocument: Bool
        var didRecognizeDocument: Bool
        var notes: [String]
    }

    /// Best-effort pre-read. Never throws to callers — failures become notes.
    static func preRead(cgImage: CGImage) async -> Result {
        var notes: [String] = []
        var structuredLines: [String] = []
        var didSegment = false
        var didRecognize = false

        if #available(iOS 18.0, *) {
            do {
                let request = DetectDocumentSegmentationRequest()
                // `perform(on:)` returns `DetectedDocumentObservation?`, not an array.
                if let _ = try await request.perform(on: cgImage) {
                    didSegment = true
                    notes.append("DetectDocumentSegmentationRequest: found document region")
                } else {
                    notes.append("DetectDocumentSegmentationRequest: no document region")
                }
            } catch {
                notes.append("DetectDocumentSegmentationRequest skipped: \(error.localizedDescription)")
            }
        } else {
            notes.append("DetectDocumentSegmentationRequest unavailable (requires iOS 18+)")
        }

        if #available(iOS 26.0, *) {
            do {
                let request = RecognizeDocumentsRequest()
                let observations = try await request.perform(on: cgImage)
                if let document = observations.first?.document {
                    didRecognize = true
                    structuredLines = extractLines(from: document)
                    notes.append(
                        "RecognizeDocumentsRequest: \(structuredLines.count) line(s), tables=\(document.tables.count)"
                    )
                } else {
                    notes.append("RecognizeDocumentsRequest: no document observation")
                }
            } catch {
                notes.append("RecognizeDocumentsRequest skipped: \(error.localizedDescription)")
            }
        } else {
            notes.append("RecognizeDocumentsRequest unavailable (requires iOS 26+)")
        }

        return Result(
            structuredLines: structuredLines,
            didSegmentDocument: didSegment,
            didRecognizeDocument: didRecognize,
            notes: notes
        )
    }

    @available(iOS 26.0, *)
    private static func extractLines(from document: DocumentObservation.Container) -> [String] {
        // Preferred: full transcript split into lines (stable across SDK revisions).
        let transcript = document.text.transcript
        let fromTranscript = transcript
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if !fromTranscript.isEmpty {
            return fromTranscript
        }
        return []
    }
}
