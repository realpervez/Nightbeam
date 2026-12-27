import SwiftUI
import UIKit

/// The bike's picture with the link's state on it, at the top of Cluster Link.
struct ClusterHero: View {
    let name: String?
    let connected: Bool
    /// Artwork from n160tbt (MIT); see THIRD_PARTY_NOTICES.md.
    private static let picture = UIImage(named: "n160-hero.jpg")
    /// Shown so a rider can tell whether an update arrived.
    private static let build = "Build \(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?")"

    var body: some View {
        // The picture is an overlay, so its own width can't push the text out to the card's edge.
        Color.black.overlay {
            if let picture = Self.picture {
                Image(uiImage: picture).resizable().scaledToFill()
            }
        }
        .overlay {
            LinearGradient(colors: [.clear, .black.opacity(0.8)], startPoint: .center, endPoint: .bottom)
        }
        .overlay(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: 4) {
                Text(name ?? "Pulsar N160").font(.title2.weight(.black)).foregroundStyle(.white)
                HStack(spacing: 6) {
                    Circle().fill(connected ? Color.green : Color.orange).frame(width: 8, height: 8)
                    Text(connected ? "Dash connected" : "Dash not connected")
                        .font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
                }
            }
            .padding(.horizontal, 24).padding(.bottom, 20)
        }
        .overlay(alignment: .topTrailing) {
            Text(Self.build).font(.caption2.weight(.semibold).monospacedDigit()).foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(.black.opacity(0.45), in: Capsule())
                .padding(16)
        }
        .frame(height: 210)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.18)))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("clusterHero")
    }
}

/// Follow the phone, or stay light or dark.
enum Appearance: String, CaseIterable {
    case system, light, dark

    static let key = "appearance"

    var scheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var title: String {
        switch self {
        case .system: "Same as iPhone"
        case .light: "Light"
        case .dark: "Dark"
        }
    }
}

struct AppearanceMenu: View {
    @AppStorage(Appearance.key) private var appearance = Appearance.system

    var body: some View {
        Menu {
            Picker("Appearance", selection: $appearance) {
                ForEach(Appearance.allCases, id: \.self) { Text($0.title).tag($0) }
            }
        } label: {
            Image(systemName: "circle.lefthalf.filled")
        }
        .accessibilityLabel("Appearance")
        .accessibilityIdentifier("appearanceMenu")
    }
}
