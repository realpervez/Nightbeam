import SwiftUI
import UIKit

enum RideTheme {
    /// The red of a Brooklyn Black N160.
    static let accent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 1, green: 0.33, blue: 0.33, alpha: 1)
            : UIColor(red: 0.80, green: 0.10, blue: 0.13, alpha: 1)
    })
    /// Text on the accent.
    static let onAccent = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? .black : .white })
    /// Dark enough for white text.
    static let red = Color(red: 0.78, green: 0.13, blue: 0.16)
    /// Translucent card on a glass panel or the app backdrop.
    static let card = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(red: 0.08, green: 0.10, blue: 0.15, alpha: 0.72) : UIColor(white: 1, alpha: 0.62)
    })
    static let cardEdge = Color(uiColor: UIColor { UIColor(white: 1, alpha: $0.userInterfaceStyle == .dark ? 0.13 : 0.84) })
    static let motion = Animation.spring(response: 0.42, dampingFraction: 0.86)
}

@main
enum ClusterNavMain {
    @MainActor
    static func main() {
        // After a restart iOS can start the app for its Live Activity before the phone was ever unlocked. Settings and
        // files can't be read yet; an app that went on would take them for empty and later save over them.
        guard StorageLocation.isReadable() else { exit(0) }
        ClusterNavApp.main()
    }
}

/// Makes the model, and with it the map, once UIKit is running. SwiftUI creates the `App` before that, and a map
/// made so early has touch recognizers without the part that holds touches back: a later tap or pinch then crashed
/// in `_delayTouchesForEvent:inPhase:`. iOS also comes through here when it starts the app for the bike, without a window.
@MainActor
final class LaunchDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        TripDefaults.turnOnOnce(history: AppModel.shared.history, tracks: AppModel.shared.tracks)
        RideActions.blockRoad = { AppModel.shared.blockRoadFromLockScreen() }
        RideActions.skipStop = { AppModel.shared.skipFromLockScreen(stop: $0) }
        return true
    }
}

/// Must not touch `AppModel.shared` itself: see `LaunchDelegate`.
struct ClusterNavApp: App {
    @UIApplicationDelegateAdaptor(LaunchDelegate.self) private var launch
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup { ModelView() }
        .onChange(of: scenePhase) { _, phase in
            let model = AppModel.shared
            if phase == .background, model.mode == .simulation, model.isRiding { SimulatedRideTime.begin() }
            guard phase == .active else { return }
            SimulatedRideTime.end()
            // Safety first: overdue freshness/clear deadlines are processed before anything new is shown.
            model.foregroundSafetyCheck()
            model.checkShareInbox()
        }
    }
}

/// Its body runs only once there is a window.
private struct ModelView: View {
    var body: some View {
        let model = AppModel.shared
        RootView(onboarding: model.needsOnboarding)
            .environment(model)
            .onOpenURL { model.handleOpenURL($0) }
    }
}

/// A simulated ride has no GPS to keep the app running behind the Lock Screen. iOS allows about half
/// a minute there, enough to see the Live Activity count down.
@MainActor
private enum SimulatedRideTime {
    private static var task = UIBackgroundTaskIdentifier.invalid

    static func begin() {
        guard task == .invalid else { return }
        task = UIApplication.shared.beginBackgroundTask(withName: "Simulated ride") { end() }
    }

    static func end() {
        guard task != .invalid else { return }
        UIApplication.shared.endBackgroundTask(task)
        task = .invalid
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(Appearance.key) private var appearance = Appearance.system
    @State private var shortcutHandoff = SavedPlaceShortcutHandoff.shared
    @State private var shortcutMessage: String?
    @State private var onboarding: Bool
    /// The introduction has gone. Until then nothing else is shown, or it would take its place.
    @State private var introduced: Bool

    init(onboarding: Bool) {
        _onboarding = State(initialValue: onboarding)
        _introduced = State(initialValue: !onboarding)
    }

    var body: some View {
        tabsWithFeedback
        .sheet(item: openSheet, onDismiss: { model.groupSheetClosed() }) { sheet in
            switch sheet {
            case .destination(let pending): DestinationConfirmation(pending: pending).interactiveDismissDisabled()
            case .group: GroupSheet()
            }
        }
        .alert("Route preview", isPresented: shortcutMessageBinding) {
            Button("OK") { shortcutMessage = nil }
        } message: {
            Text(shortcutMessage ?? "")
        }
        .fullScreenCover(isPresented: $onboarding, onDismiss: {
            introduced = true
            consumeShortcutsIfActive()
        }) {
            OnboardingView {
                onboarding = false
                model.finishOnboarding()
            }
        }
        .task {
            consumeShortcutsIfActive()
            updateIdleTimer()
        }
        .onChange(of: scenePhase) { _, _ in
            consumeShortcutsIfActive()
            updateIdleTimer()
        }
        .onChange(of: model.stage) { _, _ in updateIdleTimer() }
        .onChange(of: model.navigationState) { _, _ in updateIdleTimer() }
        .onChange(of: model.guidance?.state) { _, _ in updateIdleTimer() }
        .onChange(of: shortcutHandoff.pending) { _, _ in consumeShortcutsIfActive() }
        .onChange(of: shortcutHandoff.favourite) { _, _ in consumeShortcutsIfActive() }
        .onChange(of: shortcutHandoff.ride) { _, _ in consumeShortcutsIfActive() }
        .onChange(of: model.spokenPlaces, initial: true) { _, _ in SavedPlaceAppShortcuts.updateAppShortcutParameters() }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .tint(RideTheme.accent)
        .preferredColorScheme(appearance.scheme)
    }

    private var tabs: some View {
        @Bindable var model = model
        return TabView(selection: $model.selectedTab) {
            BikeView()
                .tabItem { Label("Cluster Link", systemImage: "antenna.radiowaves.left.and.right") }
                .tag(AppModel.Tab.bike)
            RideView()
                .tabItem { Label("Maps", systemImage: "location.north.line.fill") }
                .tag(AppModel.Tab.ride)
            NavigationStack { RideHistoryView() }
                .tabItem { Label("Trips", systemImage: "road.lanes") }
                .tag(AppModel.Tab.history)
            DocumentsView()
                .tabItem { Label("Documents", systemImage: "doc.text.fill") }
                .tag(AppModel.Tab.documents)
            if model.diagnosticsTabEnabled {
                DiagnosticsView()
                    .tabItem { Label("Diagnostics", systemImage: "wrench.and.screwdriver") }
                    .tag(AppModel.Tab.diagnostics)
            }
        }
    }

    private var tabsWithFeedback: some View {
        tabs.sensoryFeedback(.success, trigger: arrivalFeedbackState, condition: shouldNotifyArrival)
    }

    private var shortcutMessageBinding: Binding<Bool> {
        Binding(get: { shortcutMessage != nil }, set: { if !$0 { shortcutMessage = nil } })
    }

    private enum ArrivalFeedbackState: Equatable {
        case other, riding, atStop, arrived
    }

    private func shouldNotifyArrival(_ old: ArrivalFeedbackState, _ new: ArrivalFeedbackState) -> Bool {
        scenePhase == .active && old == .riding && (new == .arrived || new == .atStop)
    }

    private var arrivalFeedbackState: ArrivalFeedbackState {
        switch model.stage {
        case .navigating:
            model.navigationState == .arrived || model.guidance?.state == .arrived ? .arrived : .riding
        case .atStop:
            .atStop
        default:
            .other
        }
    }

    private func updateIdleTimer() {
        let navigating: Bool
        if case .navigating = model.stage {
            navigating = model.navigationState != .arrived && model.guidance?.state != .arrived
        } else if model.stage == .freeRide {
            navigating = true
        } else {
            navigating = false
        }
        UIApplication.shared.isIdleTimerDisabled = scenePhase == .active && navigating
    }

    private func consumeShortcutsIfActive() {
        if let message = shortcutHandoff.consumeIfActive(scenePhase == .active && introduced, model: model).last {
            shortcutMessage = message
        }
    }

    private enum Sheet: Identifiable {
        case destination(AppModel.PendingDestination), group

        var id: String {
            switch self {
            case .destination(let pending): "\(pending.coordinate.latitude),\(pending.coordinate.longitude)"
            case .group: "group"
            }
        }
    }

    /// Shown from any tab: long-press on the map, search, favourites and pasted
    /// coordinates all lead to the same confirmation. Two sheets can't be up at once, so an
    /// invitation that is opened meanwhile comes first, and the destination again afterwards.
    private var openSheet: Binding<Sheet?> {
        Binding(
            get: {
                guard introduced else { return nil }
                if model.showingGroup { return .group }
                if case .confirming(let pending) = model.stage { return .destination(pending) }
                return nil
            },
            set: {
                guard $0 == nil else { return }
                if model.showingGroup { model.showingGroup = false } else { model.cancelDestination() }
            }
        )
    }
}
