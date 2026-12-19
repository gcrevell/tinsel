import Foundation
import Synchronization

/// Photos asked of a camera that streams frames. Each is answered with the first frame the camera started taking
/// at or after the time it was asked for, so the photo shows what the lights were doing by then.
public final class PhotoRequests: Sendable {
    private struct Request {
        let id: UUID
        let after: Double
        let answer: CheckedContinuation<LumaImage, any Error>
    }

    private let waiting = Mutex<[Request]>([])
    private let timeout: Duration

    public init(timeout: Duration = .seconds(3)) {
        self.timeout = timeout
    }

    /// The first frame taken at or after `time`, in the camera's clock. It throws when the task is canceled, and
    /// when no such frame comes within `timeout`.
    public func photo(after time: Double) async throws -> LumaImage {
        let id = UUID()
        let timeout = timeout
        let timer = Task { [weak self] in
            try await Task.sleep(for: timeout)
            self?.fail(id, LightError("The camera stopped sending pictures. Keep Tinsel open while mapping, then try again."))
        }
        defer { timer.cancel() }
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { answer in
                waiting.withLock { waiting in
                    if Task.isCancelled {
                        answer.resume(throwing: CancellationError())
                    } else {
                        waiting.append(Request(id: id, after: time, answer: answer))
                    }
                }
            }
        } onCancel: {
            fail(id, CancellationError())
        }
    }

    /// Answers each photo asked for by `time` with `photo()`, which is only called if one was.
    public func deliver(frameAt time: Double, _ photo: () -> LumaImage) {
        let ready = waiting.withLock { waiting in
            defer { waiting.removeAll { $0.after <= time } }
            return waiting.filter { $0.after <= time }
        }
        guard !ready.isEmpty else { return }
        let image = photo()
        for request in ready { request.answer.resume(returning: image) }
    }

    private func fail(_ id: UUID, _ error: any Error) {
        let request = waiting.withLock { waiting in
            waiting.firstIndex { $0.id == id }.map { waiting.remove(at: $0) }
        }
        request?.answer.resume(throwing: error)
    }
}
