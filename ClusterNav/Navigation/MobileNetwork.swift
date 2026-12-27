import CoreTelephony
import Foundation

/// The kind of mobile network, drawn as the dash's signal bars. iOS tells apps the kind but
/// never the strength, so the bars mean 5G, 4G, 3G, 2G or nothing.
enum MobileNetwork: Int, CaseIterable {
    case none, second, third, fourth, fifth

    var bars: Int { rawValue }

    var label: String {
        switch self {
        case .none: "no service"
        case .second: "2G"
        case .third: "3G"
        case .fourth: "4G"
        case .fifth: "5G"
        }
    }

    init(technology: String?) {
        switch technology {
        case nil: self = .none
        case CTRadioAccessTechnologyNR, CTRadioAccessTechnologyNRNSA: self = .fifth
        case CTRadioAccessTechnologyLTE: self = .fourth
        case CTRadioAccessTechnologyGPRS, CTRadioAccessTechnologyEdge, CTRadioAccessTechnologyCDMA1x: self = .second
        default: self = .third
        }
    }
}

/// Asks iOS at most every few seconds, though the dash is told every second.
@MainActor
final class MobileNetworkReader {
    private static let interval: TimeInterval = 3
    private let telephony = CTTelephonyNetworkInfo()
    private var last: (network: MobileNetwork, at: TimeInterval)?

    func current() -> MobileNetwork {
        let now = ProcessInfo.processInfo.systemUptime
        if let last, now - last.at < Self.interval { return last.network }
        let lines = telephony.serviceCurrentRadioAccessTechnology ?? [:]
        // With two SIMs, the one used for data; the other only if that is unknown.
        let technology = telephony.dataServiceIdentifier.map { lines[$0] } ?? lines.values.first
        let network = MobileNetwork(technology: technology)
        last = (network, now)
        return network
    }
}
