import CoreTelephony
import Foundation
import RideCore
import Testing
@testable import ClusterNav

/// What this N160 version adds to ClusterNav.
@MainActor
@Suite("N160 additions")
struct N160AppTests {
    private func folder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    @Test func aDocumentIsKeptReadBackAndDeleted() throws {
        let directory = folder()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = BikeDocumentStore(directory: directory)
        #expect(store.saved.isEmpty)
        #expect(store.save(Data([1, 2, 3]), as: .insurance, .front))
        #expect(store.sides(of: .insurance) == [.front] && store.sides(of: .licence).isEmpty)
        let reopened = BikeDocumentStore(directory: directory)
        #expect(reopened.data(.insurance, .front) == Data([1, 2, 3]))
        #expect(try reopened.url(.insurance, .front).resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
        reopened.delete(.insurance, .front)
        #expect(reopened.saved.isEmpty && reopened.data(.insurance, .front) == nil)
    }

    @Test func theDashGetsTheKindOfNetworkAndNoBarsWithoutInternet() {
        #expect(MobileNetwork(technology: nil).bars == 0)
        #expect(MobileNetwork(technology: CTRadioAccessTechnologyEdge).bars == 1)
        #expect(MobileNetwork(technology: CTRadioAccessTechnologyWCDMA).bars == 2)
        #expect(MobileNetwork(technology: CTRadioAccessTechnologyLTE).bars == 3)
        #expect(MobileNetwork(technology: CTRadioAccessTechnologyNR).bars == 4)

        let connectivity = FakeConnectivity()
        var dependencies = AppDependencies.virtual(ManualRideTimers(clock: ManualClock()), connectivity: connectivity)
        dependencies.mobileNetwork = { .fifth }
        let model = AppModel(defaults: UserDefaults(suiteName: UUID().uuidString)!, dependencies: dependencies)
        #expect(model.currentPhoneStatus().signal == 4)
        connectivity.set(false)
        #expect(model.currentPhoneStatus().signal == 0)
    }

    @Test func tripsAreTurnedOnOnceAndAnEarlierChoiceStays() throws {
        func stores(_ defaults: UserDefaults) -> (RideHistoryStore, RideTrackStore) {
            (RideHistoryStore(directory: folder(), now: Date(), defaults: defaults), RideTrackStore(directory: folder(), defaults: defaults))
        }
        let fresh = try #require(UserDefaults(suiteName: UUID().uuidString))
        let (history, tracks) = stores(fresh)
        TripDefaults.turnOnOnce(history: history, tracks: tracks, defaults: fresh)
        #expect(history.enabled && tracks.enabled)
        tracks.setEnabled(false)
        TripDefaults.turnOnOnce(history: history, tracks: tracks, defaults: fresh)
        #expect(!tracks.enabled, "turned off stays off")

        let chosen = try #require(UserDefaults(suiteName: UUID().uuidString))
        chosen.set(false, forKey: TripDefaults.tracksKey)
        let (oldHistory, oldTracks) = stores(chosen)
        TripDefaults.turnOnOnce(history: oldHistory, tracks: oldTracks, defaults: chosen)
        #expect(!oldHistory.enabled && !oldTracks.enabled)
    }

    @Test func alertsFollowTheirSwitchesAndSpeakOnlyTheSender() throws {
        let defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
        let alerts = DashAlerts(defaults: defaults)
        #expect(alerts.icon == .blinking, "the one seen to show text")
        alerts.icon = .steady
        #expect(DashAlerts(defaults: defaults).icon == .steady)
        let now = SystemRideClock().now
        var spoken: [String] = []
        alerts.speak = { spoken.append($0.english) }
        func arrive(linked: Bool = true) {
            alerts.message(app: "WA", sender: "Ammi", text: "kab aa rahe ho", linked: linked, at: now, date: Date())
        }
        #expect(!alerts.showsText, "off until it was seen on the dash")
        arrive()
        #expect(alerts.text(at: now, held: false) == nil && spoken == ["WhatsApp from Ammi"])
        alerts.showsText = true
        arrive(linked: false)
        #expect(alerts.text(at: now, held: false) == nil && alerts.last?.text == "WA: Ammi: kab aa rahe ho")
        arrive()
        #expect(alerts.text(at: now, held: false) == "WA: Ammi: kab aa rahe ho")
        alerts.bikeLeft()
        alerts.speaks = false
        alerts.check(PhoneBattery(percent: 15, charging: false), at: now)
        #expect(alerts.text(at: now, held: false) == "PHONE 15%" && spoken.count == 2)
        alerts.bikeLeft()
        alerts.battery = false
        alerts.check(PhoneBattery(percent: 15, charging: true), at: now)
        #expect(alerts.text(at: now, held: false) == nil)
    }

    @Test func fillsAreKeptAndTypedNumbersAreRead() throws {
        let directory = folder()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = FuelLogStore(directory: directory)
        func fill(_ day: Double, _ km: Double) -> FuelFill {
            FuelFill(date: Date(timeIntervalSince1970: day * 86_400), odometer: km, litres: 8, pricePerLitre: 105, full: true)
        }
        #expect(store.add(fill(1, 3_000)) == nil && store.add(fill(2, 3_360)) == nil)
        #expect(store.add(fill(3, 3_100)) != nil)
        #expect(FuelLogStore(directory: directory).log.kilometresPerLitre == 45)
        let india = Locale(identifier: "en_IN"), germany = Locale(identifier: "de_DE")
        #expect(FuelView.value("3,120", locale: india) == 3_120 && FuelView.value("105.41", locale: india) == 105.41)
        #expect(FuelView.value("105,41", locale: germany) == 105.41 && FuelView.value("", locale: india) == nil)
    }

    @Test func aDateIsRemindedAheadAndShownOnTheDashOnceADay() throws {
        let directory = folder()
        defer { try? FileManager.default.removeItem(at: directory) }
        let defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
        let reminders = BikeReminders(directory: directory, defaults: defaults, notifies: false)
        let calendar = Calendar.current
        let noon = try #require(calendar.date(bySettingHour: 12, minute: 0, second: 0, of: Date()))
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: noon)! }
        reminders.set(day(40), for: .insurance)
        #expect(reminders.dashLine(now: noon) == nil)
        reminders.set(day(5), for: .pollution)
        #expect(reminders.dashLine(now: noon) == "PUC 5 DAYS")
        #expect(reminders.dashLine(now: noon) == nil, "once a day")
        #expect(reminders.dashLine(now: day(6)) == "PUC EXPIRED")
        #expect(BikeReminders.alarms(for: day(40), now: noon).map(\.days) == [15, 3, 0])
        #expect(BikeReminders.alarms(for: day(5), now: noon).map(\.days) == [3, 0])
        #expect(BikeReminders(directory: directory, defaults: defaults, notifies: false).due.dates.count == 2)
    }

    @Test func everyTestArrowCanBeEncoded() {
        #expect(Set(ClusterTestView.samples.map(\.id)).count == ClusterTestView.samples.count)
        for sample in ClusterTestView.samples where sample.roundabout == nil {
            #expect(ManeuverMapper.icon(for: sample.maneuver, stepMetres: sample.metres) != nil, "\(sample.title)")
        }
    }
}
