import Foundation

/// Text the one-colour dashboard can be expected to draw: plain letters, at most 30 of them, the size of its caller name.
public enum DashText {
    public static let limit = 30

    public static func plain(_ text: String) -> String {
        let latin = text.applyingTransform(.toLatin, reverse: false)?.applyingTransform(.stripDiacritics, reverse: false) ?? text
        let kept = String(String.UnicodeScalarView(latin.unicodeScalars.map { (32..<127).contains($0.value) ? $0 : " " }))
        return kept.split(separator: " ").joined(separator: " ")
    }

    public static func line(_ text: String) -> String {
        String(plain(text).prefix(limit)).trimmingCharacters(in: .whitespaces)
    }

    /// "WA: Ammi", or "WA: Ammi: on my way" when the message is given too.
    public static func message(app: String, sender: String, text: String = "") -> String {
        let who = plain(sender), what = plain(text)
        let body = [who.isEmpty ? "new message" : who, what].filter { !$0.isEmpty }.joined(separator: ": ")
        return line("\(plain(app)): \(body)")
    }
}

/// Short notices waiting for the dashboard, shown one at a time. They borrow the caller name, so they give way to
/// anything that matters more: while `held` (a real call, a turn close ahead) none is shown.
public struct DashNotices: Sendable {
    private struct Notice: Sendable, Equatable {
        let text: String
        let urgent: Bool
        let postedAt: MonotonicInstant
    }

    public static let shownFor: Duration = .seconds(6)
    /// The dashboard must read "no call" in between, or two notices look like one.
    public static let gap: Duration = .seconds(2)
    /// An old message isn't news; a low battery still is.
    public static let staleAfter: Duration = .seconds(60)
    public static let urgentStaleAfter: Duration = .seconds(600)
    public static let mostWaiting = 3

    private var waiting: [Notice] = []
    private var showing: (notice: Notice, since: MonotonicInstant)?
    private var quietUntil: MonotonicInstant?

    public init() {}

    public mutating func post(_ text: String, urgent: Bool = false, at now: MonotonicInstant) {
        let text = DashText.line(text)
        guard !text.isEmpty, showing?.notice.text != text, !waiting.contains(where: { $0.text == text }) else { return }
        let notice = Notice(text: text, urgent: urgent, postedAt: now)
        waiting.insert(notice, at: urgent ? waiting.firstIndex { !$0.urgent } ?? waiting.endIndex : waiting.endIndex)
        // Too many: the oldest ordinary one goes first.
        if waiting.count > Self.mostWaiting { waiting.remove(at: waiting.firstIndex { !$0.urgent } ?? 0) }
    }

    /// What to show now, nil for nothing.
    public mutating func text(at now: MonotonicInstant, held: Bool) -> String? {
        waiting.removeAll { now.duration(since: $0.postedAt) > ($0.urgent ? Self.urgentStaleAfter : Self.staleAfter) }
        if let current = showing {
            let shown = now.duration(since: current.since)
            if !held, shown < Self.shownFor { return current.notice.text }
            showing = nil
            quietUntil = now + Self.gap
            // Cut off before it could be read: once more later.
            if held, shown < Self.shownFor / 2 { waiting.insert(current.notice, at: 0) }
            return nil
        }
        guard !held, !waiting.isEmpty, quietUntil.map({ now >= $0 }) ?? true else { return nil }
        let next = waiting.removeFirst()
        showing = (next, now)
        return next.text
    }

    public mutating func removeAll() {
        waiting = []
        showing = nil
    }
}

/// Notices about the phone's own battery: once at each level on the way down, and when the charger comes or goes.
public struct PhoneBatteryWatch: Sendable {
    public enum Event: Sendable, Equatable {
        case low(Int), charging(Int), chargerOff(Int)

        public var text: String {
            switch self {
            case .low(let percent): "PHONE \(percent)%"
            case .charging(let percent): "CHARGING \(percent)%"
            case .chargerOff(let percent): "CHARGER OFF \(percent)%"
            }
        }
    }

    public static let levels = [20, 10, 5]
    private var charging: Bool?
    private var warned = Int.max

    public init() {}

    /// Called often; answers only when there is news. The first reading tells about a battery that is already low.
    public mutating func update(percent: Int, charging now: Bool) -> Event? {
        let before = charging
        charging = now
        let reached = Self.levels.last { percent <= $0 }
        if now {
            warned = .max
            return before == false ? .charging(percent) : nil
        }
        if before == true {
            warned = reached ?? .max
            return .chargerOff(percent)
        }
        guard let reached, reached < warned else { return nil }
        warned = reached
        return .low(percent)
    }
}
