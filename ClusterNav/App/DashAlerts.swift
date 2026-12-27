import Foundation
import Observation
import RideCore
import UIKit

/// The phone's own battery, replaceable in tests.
struct PhoneBattery: Equatable {
    var percent: Int
    var charging: Bool

    /// Nil when iOS doesn't say, as in the simulator.
    @MainActor
    static func current() -> PhoneBattery? {
        let device = UIDevice.current
        guard device.batteryLevel >= 0, device.batteryState != .unknown else { return nil }
        return PhoneBattery(percent: Int((device.batteryLevel * 100).rounded()), charging: device.batteryState != .unplugged)
    }
}

/// What the rider wants to be told on the dash and in the helmet. Real calls are the dash's own business:
/// it gets them, and the caller's name, from iOS.
@MainActor
@Observable
final class DashAlerts {
    /// Off until the rider has seen the test text on their own dash.
    var showsText: Bool { didSet { defaults.set(showsText, forKey: "dashAlertsText") } }
    /// Blinking is the one seen to show text; the others are for the rider to try.
    var icon: NoticeIcon { didSet { defaults.set(icon.rawValue, forKey: "dashAlertsIcon") } }
    var messages: Bool { didSet { defaults.set(messages, forKey: "dashAlertsMessages") } }
    var battery: Bool { didSet { defaults.set(battery, forKey: "dashAlertsBattery") } }
    var speaks: Bool { didSet { defaults.set(speaks, forKey: "dashAlertsSpeak") } }
    /// The last thing asked of it, so a shortcut can be checked without riding.
    private(set) var last: (text: String, at: Date)?

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var notices = DashNotices()
    @ObservationIgnored private var watch = PhoneBatteryWatch()
    @ObservationIgnored var speak: ((SpokenLine) -> Void)?

    init(defaults: UserDefaults) {
        self.defaults = defaults
        showsText = defaults.bool(forKey: "dashAlertsText")
        icon = defaults.string(forKey: "dashAlertsIcon").flatMap(NoticeIcon.init) ?? .blinking
        messages = defaults.object(forKey: "dashAlertsMessages") as? Bool ?? true
        battery = defaults.object(forKey: "dashAlertsBattery") as? Bool ?? true
        speaks = defaults.object(forKey: "dashAlertsSpeak") as? Bool ?? true
    }

    func message(app: String, sender: String, text: String, linked: Bool, at now: MonotonicInstant, date: Date) {
        let line = DashText.message(app: app, sender: sender, text: text)
        last = (line, date)
        guard messages, linked else { return }
        if showsText { notices.post(line, at: now) }
        let name = app.uppercased() == "WA" ? "WhatsApp" : app
        // Only who it is from: a whole message is too much to listen to while riding.
        if speaks { speak?(SpokenLine("\(name) from \(sender)", "\(name) de \(sender)")) }
    }

    func check(_ now: PhoneBattery?, at instant: MonotonicInstant) {
        guard let now, let event = watch.update(percent: now.percent, charging: now.charging), battery else { return }
        if showsText { notices.post(event.text, urgent: true, at: instant) }
        guard speaks else { return }
        switch event {
        case .low(let percent): speak?(SpokenLine("Phone battery \(percent) percent", "Batería del teléfono al \(percent) por ciento"))
        case .charging: speak?(SpokenLine("Phone charging", "Teléfono cargando"))
        case .chargerOff(let percent): speak?(SpokenLine("Phone stopped charging, \(percent) percent", "El teléfono dejó de cargar, \(percent) por ciento"))
        }
    }

    func papers(_ text: String, at now: MonotonicInstant) {
        if showsText { notices.post(text, at: now) }
    }

    /// The parked test, whatever the switches say.
    func test(_ text: String, at now: MonotonicInstant) {
        notices.removeAll()
        notices.post(text, urgent: true, at: now)
    }

    func text(at now: MonotonicInstant, held: Bool) -> String? { notices.text(at: now, held: held) }

    /// A new connection starts over, so a battery that is already low is told again.
    func bikeConnected() { watch = PhoneBatteryWatch() }
    func bikeLeft() { notices.removeAll() }
}
