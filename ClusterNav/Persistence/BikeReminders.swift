import Foundation
import Observation
import UserNotifications

enum BikeDue: String, CaseIterable, Codable, Identifiable, Sendable {
    case insurance, pollution, licence, service

    var id: String { rawValue }

    var title: String {
        switch self {
        case .insurance: "Insurance"
        case .pollution: "Pollution certificate (PUC)"
        case .licence: "Driving licence"
        case .service: "Next service"
        }
    }

    /// For the dash.
    var short: String {
        switch self {
        case .insurance: "INSURANCE"
        case .pollution: "PUC"
        case .licence: "LICENCE"
        case .service: "SERVICE"
        }
    }
}

struct DueDates: Codable, Equatable, Sendable {
    var dates: [BikeDue: Date] = [:]
    var serviceOdometer: Double?
}

/// The dates the rider entered, and iPhone notifications ahead of them.
@MainActor
@Observable
final class BikeReminders {
    static let daysAhead = [15, 3, 0]
    static let dashDaysAhead = 15

    private(set) var due = DueDates()
    private(set) var problem: String?
    private(set) var notificationsAllowed = true
    @ObservationIgnored private let file: RecordFile<DueDates>
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let notifies: Bool

    init(directory: URL, defaults: UserDefaults, notifies: Bool) {
        self.defaults = defaults
        self.notifies = notifies
        file = RecordFile(directory: directory, name: "reminders.json", schemaVersion: 1, maxBytes: 10_000)
        do {
            due = try file.load() ?? DueDates()
        } catch {
            problem = "The dates couldn't be read. They are kept as they are."
        }
    }

    func set(_ date: Date?, for item: BikeDue) {
        var changed = due
        changed.dates[item] = date
        guard save(changed) else { return }
        Task { await schedule(item) }
    }

    func setServiceOdometer(_ kilometres: Double?) {
        var changed = due
        changed.serviceOdometer = kilometres
        _ = save(changed)
    }

    private func save(_ changed: DueDates) -> Bool {
        do {
            try file.save(changed)
            due = changed
            problem = nil
            return true
        } catch {
            problem = "The dates couldn't be saved on this phone."
            return false
        }
    }

    static func days(until date: Date, from now: Date, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
    }

    /// "PUC 5 DAYS" for whatever is due soonest, once a day.
    func dashLine(now: Date) -> String? {
        guard let next = due.dates.min(by: { $0.value < $1.value }) else { return nil }
        let days = Self.days(until: next.value, from: now)
        guard days <= Self.dashDaysAhead else { return nil }
        let today = Calendar.current.startOfDay(for: now)
        guard defaults.object(forKey: "reminderShownOn") as? Date != today else { return nil }
        defaults.set(today, forKey: "reminderShownOn")
        return switch days {
        case ..<0: next.key == .service ? "SERVICE OVERDUE" : "\(next.key.short) EXPIRED"
        case 0: "\(next.key.short) TODAY"
        case 1: "\(next.key.short) 1 DAY"
        default: "\(next.key.short) \(days) DAYS"
        }
    }

    /// Nine in the morning, on each day still to come.
    static func alarms(for date: Date, now: Date, calendar: Calendar = .current) -> [(days: Int, at: Date)] {
        daysAhead.compactMap { days in
            guard let day = calendar.date(byAdding: .day, value: -days, to: date),
                  let at = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day), at > now else { return nil }
            return (days, at)
        }
    }

    private func schedule(_ item: BikeDue) async {
        guard notifies else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: Self.daysAhead.map { "\(item.rawValue)-\($0)" })
        guard due.dates[item] != nil else { return }
        notificationsAllowed = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        // It may have been changed while iOS was asking.
        guard notificationsAllowed, let date = due.dates[item] else { return }
        for alarm in Self.alarms(for: date, now: Date()) {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = alarm.days == 0 ? "Due today." : "Due in \(alarm.days) days, on \(date.formatted(date: .abbreviated, time: .omitted))."
            content.sound = .default
            let when = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: alarm.at)
            try? await center.add(UNNotificationRequest(identifier: "\(item.rawValue)-\(alarm.days)", content: content,
                                                        trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false)))
        }
    }
}
