import Foundation

/// One visit to the pump.
public struct FuelFill: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var date: Date
    /// The dashboard's odometer, in kilometres.
    public var odometer: Double
    public var litres: Double
    public var pricePerLitre: Double
    /// Mileage can only be worked out between two full tanks.
    public var full: Bool

    public init(id: UUID = UUID(), date: Date, odometer: Double, litres: Double, pricePerLitre: Double, full: Bool) {
        self.id = id
        self.date = date
        self.odometer = odometer
        self.litres = litres
        self.pricePerLitre = pricePerLitre
        self.full = full
    }

    public var cost: Double { litres * pricePerLitre }
}

public struct FuelLog: Codable, Sendable, Equatable {
    /// The Pulsar N160's tank.
    public static let tankLitres = 14.0
    /// Kept back when saying where to fill up.
    public static let reserveLitres = 2.5

    public enum Problem: Error, Sendable, Equatable {
        case odometer, litres, price
        /// Another fill already has a higher reading on an earlier day, or the other way round.
        case order(Double)
    }

    /// Lowest odometer first.
    public private(set) var fills: [FuelFill] = []

    public init() {}

    public mutating func add(_ fill: FuelFill) throws(Problem) {
        guard fill.odometer.isFinite, fill.odometer > 0, fill.odometer < 1_000_000 else { throw .odometer }
        guard fill.litres.isFinite, fill.litres > 0, fill.litres <= Self.tankLitres + 1 else { throw .litres }
        guard fill.pricePerLitre.isFinite, fill.pricePerLitre > 0, fill.pricePerLitre < 1_000 else { throw .price }
        for other in fills where other.id != fill.id {
            if other.odometer == fill.odometer || (other.odometer > fill.odometer) != (other.date > fill.date) { throw .order(other.odometer) }
        }
        fills.removeAll { $0.id == fill.id }
        fills.append(fill)
        fills.sort { $0.odometer < $1.odometer }
    }

    public mutating func remove(_ id: UUID) { fills.removeAll { $0.id == id } }

    public struct Stretch: Sendable, Equatable {
        /// The full fill that ends it.
        public let fill: UUID
        public let kilometres: Double
        public let litres: Double
        public let cost: Double
        public var kilometresPerLitre: Double { kilometres / litres }
    }

    /// From one full tank to the next. What was put in after the first, small fills included, is what was burnt.
    public var stretches: [Stretch] {
        var result: [Stretch] = []
        var start: Double?
        var litres = 0.0, cost = 0.0
        for fill in fills {
            litres += fill.litres
            cost += fill.cost
            guard fill.full else { continue }
            if let start { result.append(Stretch(fill: fill.id, kilometres: fill.odometer - start, litres: litres, cost: cost)) }
            start = fill.odometer
            litres = 0
            cost = 0
        }
        return result
    }

    public var kilometresPerLitre: Double? {
        let all = stretches
        guard !all.isEmpty else { return nil }
        return all.reduce(0) { $0 + $1.kilometres } / all.reduce(0) { $0 + $1.litres }
    }

    public var costPerKilometre: Double? {
        let all = stretches
        guard !all.isEmpty else { return nil }
        return all.reduce(0) { $0 + $1.cost } / all.reduce(0) { $0 + $1.kilometres }
    }

    /// The reading to fill up by, from the last full tank, what was added since and the average so far.
    public var fillUpBy: Double? {
        guard let average = kilometresPerLitre, let last = fills.last(where: \.full) else { return nil }
        let added = fills.filter { $0.odometer > last.odometer }.reduce(0) { $0 + $1.litres }
        // What was added after a full tank only replaces what was burnt.
        return last.odometer + (Self.tankLitres + added - Self.reserveLitres) * average
    }
}
