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
        var dependencies = AppDependencies.virtual(ManualRideTimers(), connectivity: connectivity)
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

    @Test func everyTestArrowCanBeEncoded() {
        #expect(Set(ClusterTestView.samples.map(\.id)).count == ClusterTestView.samples.count)
        for sample in ClusterTestView.samples where sample.roundabout == nil {
            #expect(ManeuverMapper.icon(for: sample.maneuver, stepMetres: sample.metres) != nil, "\(sample.title)")
        }
    }
}
