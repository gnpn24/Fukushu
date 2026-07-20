import Foundation
import Observation

@MainActor
@Observable
final class StudyTimerStore {
    private(set) var startedAt: Date?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let storageKey = "studyTimerStartedAt"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let storedValue = defaults.double(forKey: storageKey)
        if storedValue > 0 {
            startedAt = Date(timeIntervalSince1970: storedValue)
        }
    }

    var isRunning: Bool { startedAt != nil }

    func start(at date: Date = .now) {
        startedAt = date
        defaults.set(date.timeIntervalSince1970, forKey: storageKey)
    }

    func elapsedSeconds(at date: Date = .now) -> Int {
        guard let startedAt else { return 0 }
        return max(0, Int(date.timeIntervalSince(startedAt)))
    }

    @discardableResult
    func stop(at date: Date = .now) -> (startedAt: Date, endedAt: Date, seconds: Int)? {
        guard let startedAt else { return nil }
        let seconds = max(1, Int(date.timeIntervalSince(startedAt)))
        self.startedAt = nil
        defaults.removeObject(forKey: storageKey)
        return (startedAt, date, seconds)
    }

    func cancel() {
        startedAt = nil
        defaults.removeObject(forKey: storageKey)
    }
}
