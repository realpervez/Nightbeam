import Foundation

/// Trips are recorded from the first start of this app. Both switches stay in Trips > settings, and a choice
/// that was made before, or later, is never changed.
@MainActor
enum TripDefaults {
    static let doneKey = "tripsTurnedOnOnce"
    static let tracksKey = "rideTracksEnabled"

    static func turnOnOnce(history: RideHistoryStore, tracks: RideTrackStore, defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: doneKey) else { return }
        defaults.set(true, forKey: doneKey)
        guard defaults.object(forKey: tracksKey) == nil else { return }
        if !history.enabled { history.setEnabled(true) }
        tracks.setEnabled(true)
    }
}
