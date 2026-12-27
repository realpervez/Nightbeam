import RideCore
import SwiftUI
import UniformTypeIdentifiers

/// GPX routes on the Maps tab: import, ride either way, rename and remove.
struct SavedRoutesSection: View {
    @Environment(AppModel.self) private var model
    @State private var importing = false
    @State private var confirmingDiscard = false

    var body: some View {
        Section {
            ForEach(model.routes.routes) { SavedRouteRow(route: $0) }
            Button("Import a GPX file", systemImage: "square.and.arrow.down") { importing = true }
                .accessibilityIdentifier("importGPXButton")
                .fileImporter(isPresented: $importing, allowedContentTypes: [SharedGPX.type, .xml]) { result in
                    if case .success(let url) = result { Task { await model.importRoute(from: url) } }
                }
            if let message = model.routeMessage ?? model.routes.problem {
                Text(message).font(.footnote).foregroundStyle(.secondary)
                    .accessibilityIdentifier("routeMessage")
            }
            if model.routes.isBlocked {
                Button("Discard saved routes", role: .destructive) { confirmingDiscard = true }
                    .confirmationDialog("Discard the saved routes? They can't be read by this version.",
                                        isPresented: $confirmingDiscard, titleVisibility: .visible) {
                        Button("Discard", role: .destructive) { model.routes.discardStored() }
                    }
            }
        } header: {
            Text("GPX routes")
        } footer: {
            Text("Follows the line in the file. Turns are worked out from its shape, so there are no road names. Sharing sends the whole line, which may begin at your home; the menu can leave out both ends.")
        }
    }

    static func detail(_ route: SavedRoute) -> String {
        var distance = Format.distance(route.distanceMetres)
        if let climb = route.elevation?.ascent, climb >= 50 { distance += " · \(Int(climb)) m of climbing" }
        if let count = route.waypoints?.count, count > 0 { distance += " · \(count) \(count == 1 ? "pin" : "pins")" }
        return route.longestGapMetres > 500
            ? "\(distance) · has a \(Format.distance(route.longestGapMetres)) gap with no road shown" : distance
    }
}

private struct SavedRouteRow: View {
    @Environment(AppModel.self) private var model
    @Environment(NameQuestion.self) private var nameQuestion
    let route: SavedRoute

    var body: some View {
        HStack {
            Button {
                model.rideRoute(SavedRouteRef(id: route.id))
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "point.bottomleft.forward.to.point.topright.scurvepath.fill")
                        .foregroundStyle(.tint)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(route.name).foregroundStyle(Color.primary)
                        Text(SavedRoutesSection.detail(route)).font(.caption).foregroundStyle(Color.secondary)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("route-\(route.name)")
            RowShareButton(file: SharedGPX(name: route.name) { [model] in model.routeFile(route.id, withoutEnds: false) })
            RowMenu(name: route.name) {
                Button("Ride it in reverse", systemImage: "arrow.uturn.backward") {
                    model.rideRoute(SavedRouteRef(id: route.id, reversed: true))
                }
                if route.distanceMetres >= 2_500 {
                    let file = SharedGPX(name: route.name) { [model] in model.routeFile(route.id, withoutEnds: true) }
                    ShareLink(item: file, preview: file.preview) {
                        Label("Share without at least 500 m at each end", systemImage: "square.and.arrow.up")
                    }
                }
                Button("Rename", systemImage: "pencil") {
                    nameQuestion.ask("Rename route", current: route.name) { [model, id = route.id] in
                        model.routes.rename(id, to: $0)
                    }
                }
                Button("Remove", systemImage: "trash", role: .destructive) { model.deleteRoute(route.id) }
            }
        }
        .buttonStyle(.borderless)
        .swipeActions { Button("Remove", role: .destructive) { model.deleteRoute(route.id) } }
    }
}
