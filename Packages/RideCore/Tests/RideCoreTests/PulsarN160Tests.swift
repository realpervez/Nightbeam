import Testing
@testable import RideCore

/// The exact bytes a Pulsar N160 dashboard accepted on 27 Dec 2026, sent by hand with nRF Connect.
@Suite("Pulsar N160 bytes seen on the bike")
struct PulsarN160Tests {
    private func hex(_ bytes: [UInt8]) -> String {
        bytes.map { byte in
            let s = String(byte, radix: 16, uppercase: true)
            return s.count == 1 ? "0" + s : s
        }.joined()
    }

    @Test func phoneStatusIsWhatTheDashAccepted() {
        let packet = GeneralStatusEncoder.encode(.legacy55, GeneralStatusFields(batteryBars: 1, signal: 4, heartbeat: 1))
        #expect(hex(packet) == "C508040001" + String(repeating: "00", count: 48) + "0100")
    }

    @Test func rightTurnIsWhatTheDashAccepted() throws {
        let frame = try TbtFrame.encode(TbtFields(frameType: .navigation, icon: 74, isAM: false, stepMetres: 200,
                                                  totalMetres: 1_500, etaHour: 3, etaMinute: 0))
        #expect(hex(frame) == "914A0000C80000033200010004" + String(repeating: "00", count: 34) + "DD")
    }
}
