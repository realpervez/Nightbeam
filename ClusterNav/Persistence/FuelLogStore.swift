import Foundation
import Observation
import RideCore

/// The rider's fills, on this phone only.
@MainActor
@Observable
final class FuelLogStore {
    private(set) var log = FuelLog()
    private(set) var problem: String?
    @ObservationIgnored private let file: RecordFile<FuelLog>

    init(directory: URL) {
        file = RecordFile(directory: directory, name: "fuel-log.json", schemaVersion: 1, maxBytes: 1_000_000)
        do {
            log = try file.load() ?? FuelLog()
        } catch {
            problem = "The fuel log couldn't be read. It is kept as it is."
        }
    }

    /// Nil when it was saved, else what to tell the rider.
    func add(_ fill: FuelFill) -> String? {
        var changed = log
        do {
            try changed.add(fill)
        } catch .odometer {
            return "Enter the odometer reading in km."
        } catch .litres {
            return "Enter the litres. The N160's tank holds \(Int(FuelLog.tankLitres))."
        } catch .price {
            return "Enter the price of one litre."
        } catch .order(let other) {
            return "This doesn't fit with the fill at \(Int(other)) km. Check the reading and the date."
        } catch {
            return "This fill couldn't be added."
        }
        return save(changed)
    }

    func remove(_ id: UUID) {
        var changed = log
        changed.remove(id)
        problem = save(changed)
    }

    private func save(_ changed: FuelLog) -> String? {
        do {
            try file.save(changed)
            log = changed
            problem = nil
            return nil
        } catch {
            return "The fuel log couldn't be saved on this phone."
        }
    }
}
