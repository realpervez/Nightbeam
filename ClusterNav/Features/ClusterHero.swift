import SwiftUI
import UIKit

/// A blueprint of the bike at the top of Cluster Link. Only its lines are in the picture, so it lies on
/// the page itself: light lines on dark, dark lines on light.
struct ClusterHero: View {
    @Environment(\.colorScheme) private var colorScheme
    private static let onDark = UIImage(named: "n160-blueprint-dark.png")
    private static let onLight = UIImage(named: "n160-blueprint-light.png")

    var body: some View {
        if let picture = colorScheme == .dark ? Self.onDark : Self.onLight {
            Image(uiImage: picture).resizable().interpolation(.high).scaledToFit()
                .frame(maxWidth: .infinity)
                .accessibilityLabel("Blueprint of a Pulsar N160")
                .accessibilityIdentifier("clusterHero")
        }
    }
}

/// Shown so a rider can tell whether an update arrived.
struct AppVersionLine: View {
    private static let text: String = {
        let info = Bundle.main.infoDictionary ?? [:]
        return "Nightbeam \(info["CFBundleShortVersionString"] as? String ?? "?") · build \(info["CFBundleVersion"] as? String ?? "?")"
    }()

    var body: some View {
        Text(Self.text).font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("appVersion")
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
