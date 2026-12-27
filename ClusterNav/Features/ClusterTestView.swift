import RideCore
import SwiftUI

/// Parked test arrows, after n160tbt's cluster test page. They use only the arrow channel (0110).
struct ClusterTestView: View {
    struct Sample: Identifiable {
        let title: String
        let symbol: String
        let maneuver: Maneuver
        let metres: Int
        var roundabout: RoundaboutDirection?
        var id: String { title }
    }

    static let samples = [
        Sample(title: "Turn right", symbol: "arrow.turn.up.right", maneuver: .turnRight, metres: 200),
        Sample(title: "Turn left", symbol: "arrow.turn.up.left", maneuver: .turnLeft, metres: 200),
        Sample(title: "Straight", symbol: "arrow.up", maneuver: .straight, metres: 500),
        Sample(title: "Bear right", symbol: "arrow.up.right", maneuver: .slightRight, metres: 150),
        Sample(title: "Bear left", symbol: "arrow.up.left", maneuver: .slightLeft, metres: 150),
        Sample(title: "Sharp right", symbol: "arrow.down.right", maneuver: .sharpRight, metres: 300),
        Sample(title: "Sharp left", symbol: "arrow.down.left", maneuver: .sharpLeft, metres: 300),
        Sample(title: "U-turn right", symbol: "arrow.uturn.right", maneuver: .uTurnRight, metres: 200),
        Sample(title: "U-turn left", symbol: "arrow.uturn.left", maneuver: .uTurnLeft, metres: 200),
        Sample(title: "Keep left", symbol: "arrow.triangle.branch", maneuver: .keepLeft, metres: 250),
        Sample(title: "Fork right", symbol: "arrow.triangle.branch", maneuver: .forkRight, metres: 250),
        Sample(title: "Roundabout", symbol: "arrow.triangle.2.circlepath", maneuver: .roundaboutClockwise, metres: 300, roundabout: .straight),
        Sample(title: "Arrived", symbol: "flag.checkered", maneuver: .arrival, metres: 0),
    ]

    @Environment(AppModel.self) private var model
    @State private var sent: String?

    private var blocked: String? {
        if let reason = model.diagnosticsLockReason { return reason }
        return model.bike.state.isReady ? nil : "Connect to the bike first."
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Label("Park the bike. Ignition on, engine off.", systemImage: "parkingsign.circle")
                    .font(.subheadline.weight(.semibold))
                if let blocked {
                    Label(blocked, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                        .accessibilityIdentifier("clusterTestBlocked")
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 12) {
                    ForEach(Self.samples) { sample in
                        Button {
                            model.sendTestFrame(sample.maneuver, stepMetres: sample.metres,
                                                roundaboutDirection: sample.roundabout, for: .seconds(30))
                            sent = sample.title
                        } label: {
                            VStack(spacing: 8) {
                                Image(systemName: sample.symbol).font(.title2.weight(.bold)).foregroundStyle(RideTheme.accent)
                                Text(sample.title).font(.subheadline.weight(.semibold))
                                Text(Format.distance(Double(sample.metres))).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: 96)
                            .background(RideTheme.card, in: RoundedRectangle(cornerRadius: 18))
                            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(sent == sample.title ? RideTheme.accent : RideTheme.cardEdge))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityIdentifier("clusterTest-\(sample.title)")
                    }
                }
                .disabled(blocked != nil)
                Button("Clear the dash", role: .destructive) {
                    model.clearTestFrame()
                    sent = nil
                }
                .buttonStyle(PillStyle())
                .disabled(blocked != nil)
                .accessibilityIdentifier("clusterTestClear")
                Text("Each arrow stays for 30 seconds unless you send another. This page sends arrows only; text is tried under Alerts.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .padding()
        }
        .background(RideBackdrop())
        .navigationTitle("Test the dash")
        .navigationBarTitleDisplayMode(.inline)
    }
}
