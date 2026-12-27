import LocalAuthentication
import PhotosUI
import SwiftUI
import UIKit

struct DocumentsView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var store = BikeDocumentStore()
    @State private var unlocked = false
    @State private var asking = false

    var body: some View {
        NavigationStack {
            Group {
                if unlocked {
                    list
                } else {
                    lock
                }
            }
            .navigationTitle("Documents")
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { unlocked = false }
        }
    }

    private var list: some View {
        List {
            Group {
                if let problem = store.problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle").foregroundStyle(.orange) }
                }
                Section {
                    NavigationLink {
                        RemindersView()
                    } label: {
                        Label("Expiry and service reminders", systemImage: "calendar.badge.clock")
                    }
                    .accessibilityIdentifier("remindersLink")
                }
                Section {
                    ForEach(BikeDocument.allCases) { document in
                        NavigationLink {
                            DocumentDetailView(document: document, store: store)
                        } label: {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(document.title).font(.headline)
                                    Text(status(document)).font(.caption).foregroundStyle(.secondary)
                                }
                            } icon: {
                                Image(systemName: document.symbol).foregroundStyle(RideTheme.accent)
                            }
                            .padding(.vertical, 6)
                        }
                        .accessibilityIdentifier("document-\(document.rawValue)")
                    }
                } footer: {
                    Text("Kept only on this iPhone and left out of backups, so deleting the app deletes them. Carry the originals, or use DigiLocker, where you need an official copy.")
                }
            }
            .listRowBackground(RideTheme.card)
        }
        .rideListStyle()
    }

    private var lock: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.doc").font(.system(size: 52, weight: .semibold)).foregroundStyle(RideTheme.accent)
            Text("Your bike's papers").font(.title2.weight(.bold))
            Text("Unlock with Face ID or your passcode.").foregroundStyle(.secondary)
            Button { Task { await unlock() } } label: { Text("Unlock") }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(asking)
                .accessibilityIdentifier("unlockDocuments")
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RideBackdrop())
    }

    private func status(_ document: BikeDocument) -> String {
        let sides = store.sides(of: document)
        return sides.isEmpty ? "Not added" : sides.map(\.title).joined(separator: " and ") + " saved"
    }

    private func unlock() async {
        asking = true
        defer { asking = false }
        let context = LAContext()
        // A phone without a passcode has nothing to ask for.
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else {
            unlocked = true
            return
        }
        unlocked = (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Show your bike's documents")) ?? false
    }
}

struct DocumentDetailView: View {
    let document: BikeDocument
    let store: BikeDocumentStore
    @State private var scanning: DocumentSide?
    @State private var deleting: DocumentSide?
    @State private var viewing: DocumentSide?
    @State private var picked: PhotosPickerItem?
    @State private var pickingFor = DocumentSide.front
    @State private var picking = false

    var body: some View {
        List {
            ForEach(DocumentSide.allCases) { side in
                Section(side.title) {
                    if store.has(document, side), let image = store.data(document, side).flatMap(UIImage.init(data:)) {
                        Button { viewing = side } label: {
                            Image(uiImage: image).resizable().scaledToFit()
                                .frame(maxWidth: .infinity, maxHeight: 220)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .accessibilityLabel("Show \(side.title.lowercased()) full screen")
                        ShareLink(item: store.url(document, side))
                        Button("Delete", role: .destructive) { deleting = side }
                    }
                    if DocumentScanner.isAvailable {
                        Button(store.has(document, side) ? "Scan again" : "Scan with camera", systemImage: "doc.viewfinder") { scanning = side }
                    }
                    Button("Choose a photo", systemImage: "photo") {
                        pickingFor = side
                        picking = true
                    }
                }
                .listRowBackground(RideTheme.card)
            }
            if let problem = store.problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle").foregroundStyle(.orange) }
            }
        }
        .rideListStyle()
        .navigationTitle(document.title)
        .navigationBarTitleDisplayMode(.inline)
        .photosPicker(isPresented: $picking, selection: $picked, matching: .images)
        .onChange(of: picked) { _, item in
            guard let item else { return }
            let side = pickingFor
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) { keep(image, side) }
                picked = nil
            }
        }
        .fullScreenCover(item: $scanning) { side in
            DocumentScanner { pages in
                if let first = pages.first { keep(first, side) }
                // Two pages in one go are the two sides of a card.
                if side == .front, pages.count > 1 { keep(pages[1], .back) }
                scanning = nil
            }
            .ignoresSafeArea()
        }
        .fullScreenCover(item: $viewing) { side in
            DocumentFullScreen(image: store.data(document, side).flatMap(UIImage.init(data:)))
        }
        .alert("Delete this side?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), presenting: deleting) { side in
            Button("Delete", role: .destructive) { store.delete(document, side) }
            Button("Cancel", role: .cancel) {}
        } message: { side in
            Text("The \(side.title.lowercased()) of \(document.title) can't be brought back.")
        }
    }

    private func keep(_ image: UIImage, _ side: DocumentSide) {
        guard let jpeg = image.jpegData(compressionQuality: 0.85) else { return }
        store.save(jpeg, as: document, side)
    }
}

private struct DocumentFullScreen: View {
    let image: UIImage?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var zoom: CGFloat = 1

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            if let image {
                Image(uiImage: image).resizable().scaledToFit()
                    .scaleEffect(zoom)
                    .gesture(MagnifyGesture().onChanged { zoom = min(max($0.magnification, 1), 5) }.onEnded { _ in withAnimation { zoom = 1 } })
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            GlassCircleButton(systemImage: "xmark") { dismiss() }
                .accessibilityLabel("Close")
                .padding()
        }
        // The papers lock when the app leaves the screen, and so does this copy.
        .onChange(of: scenePhase) { _, phase in if phase == .background { dismiss() } }
    }
}
