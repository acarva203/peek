import Foundation

// The launch URL carries only a short-lived, single-use grant. A tab gets
// a different credential. Background polling must never renew it.
final class Sessions {
    private let lock = NSLock()
    private var grants = [String: Date]()
    private var tabs = [String: Date]()
    private let clock: () -> Date
    init(clock: @escaping () -> Date = Date.init) { self.clock = clock }

    private func token() -> String { UUID().uuidString + UUID().uuidString }
    private func purge(_ now: Date) {
        grants = grants.filter { $0.value > now }
        tabs = tabs.filter { $0.value > now }
    }
    func launch() -> String {
        lock.lock(); defer { lock.unlock() }
        let now = clock(), grant = token()
        purge(now)
        grants[grant] = now.addingTimeInterval(60)
        return grant
    }
    func exchange(_ grant: String) -> String? {
        lock.lock(); defer { lock.unlock() }
        let now = clock()
        purge(now)
        guard grants.removeValue(forKey: grant) != nil else { return nil }
        let session = token()
        tabs[session] = now.addingTimeInterval(600)
        return session
    }
    func valid(_ key: String, active: Bool = false) -> Bool {
        lock.lock(); defer { lock.unlock() }
        let now = clock()
        guard let expires = tabs[key], expires > now else { tabs[key] = nil; return false }
        if active { tabs[key] = now.addingTimeInterval(600) }
        return true
    }
    func close(_ key:String) {
        lock.lock(); defer { lock.unlock() }
        tabs[key] = nil
    }
    func revoke() {
        lock.lock(); defer { lock.unlock() }
        grants.removeAll()
        tabs.removeAll()
    }
}
