import Foundation
import Testing
@testable import RideCore

@Suite("Notices on the dashboard")
struct DashNoticeTests {
    private let start = ManualClock().now

    @Test func textIsPlainAndFits() {
        #expect(DashText.message(app: "WA", sender: "Ammi") == "WA: Ammi")
        #expect(DashText.message(app: "WA", sender: "Ammi ❤️", text: "kab aa\nrahe ho?") == "WA: Ammi: kab aa rahe ho?")
        #expect(DashText.message(app: "WA", sender: "😀") == "WA: new message")
        #expect(DashText.message(app: "WA", sender: "José") == "WA: Jose")
        let hindi = DashText.message(app: "WA", sender: "अम्मी")
        #expect(hindi.count > 5 && hindi.utf8.allSatisfy { (32..<127).contains($0) })
        #expect(DashText.message(app: "WA", sender: "A", text: String(repeating: "x", count: 90)).utf8.count == 30)
    }

    @Test func oneAtATimeWithAGapAndNoRepeats() {
        var notices = DashNotices()
        notices.post("one", at: start)
        notices.post("one", at: start)
        notices.post("two", at: start)
        #expect(notices.text(at: start, held: false) == "one")
        #expect(notices.text(at: start + .seconds(5), held: false) == "one")
        #expect(notices.text(at: start + .seconds(6), held: false) == nil)
        #expect(notices.text(at: start + .seconds(7), held: false) == nil)
        #expect(notices.text(at: start + .seconds(8), held: false) == "two")
        #expect(notices.text(at: start + .seconds(14), held: false) == nil)
        #expect(notices.text(at: start + .seconds(20), held: false) == nil)
    }

    @Test func acallOrATurnComesFirst() {
        var notices = DashNotices()
        notices.post("news", at: start)
        #expect(notices.text(at: start, held: true) == nil)
        #expect(notices.text(at: start + .seconds(1), held: false) == "news")
        #expect(notices.text(at: start + .seconds(2), held: true) == nil, "cut off at once")
        #expect(notices.text(at: start + .seconds(5), held: false) == "news", "too short to read, so again")
        #expect(notices.text(at: start + .seconds(10), held: true) == nil)
        #expect(notices.text(at: start + .seconds(15), held: false) == nil, "long enough to have been read")
    }

    @Test func oldMessagesAreDroppedAndUrgentOnesGoFirst() {
        var notices = DashNotices()
        for name in ["a", "b", "c", "d"] { notices.post(name, at: start) }
        notices.post("PHONE 10%", urgent: true, at: start)
        #expect(notices.text(at: start, held: false) == "PHONE 10%")
        #expect(notices.text(at: start + .seconds(6), held: false) == nil)
        #expect(notices.text(at: start + .seconds(8), held: false) == "c", "only the newest wait")
        notices.post("PHONE 5%", urgent: true, at: start + .seconds(9))
        #expect(notices.text(at: start + .seconds(14), held: false) == nil)
        #expect(notices.text(at: start + .seconds(100), held: false) == "PHONE 5%")
        #expect(notices.text(at: start + .seconds(106), held: false) == nil)
        #expect(notices.text(at: start + .seconds(120), held: false) == nil, "d was too old")
    }

    @Test func aNoticeUsesTheCallerNameAndThenEndsTheCall() {
        let clock = ManualClock()
        let transport = FakeTransport()
        let c = SessionCoordinator(clock: clock, configuration: SessionConfiguration(statusProfile: .legacy55))
        c.linkReady(ClusterWritePump(transport: transport, clock: clock, link: ClusterLinkInfo(
            navigationWriteMode: .withoutResponse, statusWriteMode: .withoutResponse, maximumWriteLength: 182)))
        c.phoneStatus = PhoneStatus(batteryBars: 2, notice: "WA: Ammi")
        c.sendStatusNow()
        let shown = transport.writes.last!.bytes
        #expect(shown[1] == 2 << 3 | 1 && shown[18] == 1 && shown[20] == 8 && Array(shown[21..<29]) == Array("WA: Ammi".utf8))
        c.phoneStatus = PhoneStatus(batteryBars: 2)
        c.sendStatusNow()
        let after = transport.writes.last!.bytes
        #expect(after[1] == 2 << 3 && after[20] == 0 && after[21] == 0)
    }

    /// Same words each time; only what the dashboard is told about a call differs.
    @Test(arguments: [(NoticeIcon.none, 0, 0, 1), (.steady, 3, 1, 0), (.blinking, 1, 0, 1)])
    func theCallIconFollowsTheChoice(icon: NoticeIcon, state: UInt8, active: UInt8, noCall: UInt8) {
        let clock = ManualClock()
        let transport = FakeTransport()
        let c = SessionCoordinator(clock: clock, configuration: SessionConfiguration(statusProfile: .legacy55))
        c.linkReady(ClusterWritePump(transport: transport, clock: clock, link: ClusterLinkInfo(
            navigationWriteMode: .withoutResponse, statusWriteMode: .withoutResponse, maximumWriteLength: 182)))
        c.phoneStatus = PhoneStatus(batteryBars: 2, notice: "WA: Ammi", noticeIcon: icon)
        c.sendStatusNow()
        let shown = transport.writes.last!.bytes
        #expect(shown.count == 55 && shown[1] == 2 << 3 | state && shown[3] == active && shown[4] == noCall)
        #expect(shown[18] == 1 && shown[20] == 8 && Array(shown[21..<29]) == Array("WA: Ammi".utf8))
        c.phoneStatus = PhoneStatus(batteryBars: 2, noticeIcon: icon)
        c.sendStatusNow()
        let after = transport.writes.last!.bytes
        #expect(after[1] == 2 << 3 && after[3] == 0 && after[4] == 1 && after[18] == 0 && after[20] == 0 && after[21] == 0)
    }

    @Test func batteryNewsComesOnceEach() {
        var watch = PhoneBatteryWatch()
        #expect(watch.update(percent: 35, charging: false) == nil)
        #expect(watch.update(percent: 20, charging: false) == .low(20))
        #expect(watch.update(percent: 15, charging: false) == nil)
        #expect(watch.update(percent: 10, charging: false) == .low(10))
        #expect(watch.update(percent: 10, charging: true) == .charging(10))
        #expect(watch.update(percent: 25, charging: true) == nil)
        #expect(watch.update(percent: 25, charging: false) == .chargerOff(25))
        #expect(watch.update(percent: 20, charging: false) == .low(20))
        #expect(watch.update(percent: 5, charging: false) == .low(5))
        var low = PhoneBatteryWatch()
        #expect(low.update(percent: 12, charging: false) == .low(12), "already low when the bike connects")
        var plugged = PhoneBatteryWatch()
        #expect(plugged.update(percent: 12, charging: true) == nil)
        #expect(PhoneBatteryWatch.Event.charging(37).text == "CHARGING 37%")
    }
}

@Suite("Fuel log")
struct FuelLogTests {
    private func fill(_ day: Double, _ km: Double, _ litres: Double, full: Bool = true, price: Double = 100) -> FuelFill {
        FuelFill(date: Date(timeIntervalSince1970: day * 86_400), odometer: km, litres: litres, pricePerLitre: price, full: full)
    }

    @Test func mileageIsMeasuredFromFullTankToFullTank() throws {
        var log = FuelLog()
        try log.add(fill(1, 3_000, 5))
        #expect(log.kilometresPerLitre == nil && log.fillUpBy == nil, "one fill says nothing yet")
        try log.add(fill(3, 3_100, 3, full: false))
        #expect(log.kilometresPerLitre == nil)
        try log.add(fill(5, 3_400, 7))
        #expect(log.stretches.count == 1 && log.kilometresPerLitre == 40)
        #expect(log.costPerKilometre == 2.5)
        #expect(log.fillUpBy == 3_400 + 11.5 * 40)
        try log.add(fill(6, 3_440, 1, full: false))
        #expect(log.fillUpBy == 3_400 + 12.5 * 40)
    }

    @Test func wrongEntriesAreRefused() throws {
        var log = FuelLog()
        try log.add(fill(2, 3_000, 5))
        #expect(throws: FuelLog.Problem.order(3_000)) { try log.add(fill(3, 2_900, 5)) }
        #expect(throws: FuelLog.Problem.order(3_000)) { try log.add(fill(1, 3_100, 5)) }
        #expect(throws: FuelLog.Problem.litres) { try log.add(fill(3, 3_100, 50)) }
        #expect(throws: FuelLog.Problem.price) { try log.add(fill(3, 3_100, 5, price: 0)) }
        #expect(log.fills.count == 1)
        try log.add(fill(1, 2_900, 4))
        #expect(log.fills.map(\.odometer) == [2_900, 3_000])
    }
}
