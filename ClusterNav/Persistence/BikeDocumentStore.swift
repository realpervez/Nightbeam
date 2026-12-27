import Foundation
import Observation

enum BikeDocument: String, CaseIterable, Identifiable, Sendable {
    case licence, registration, insurance, pollution, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .licence: "Driving licence"
        case .registration: "Registration (RC)"
        case .insurance: "Insurance"
        case .pollution: "Pollution certificate (PUC)"
        case .other: "Other document"
        }
    }

    var symbol: String {
        switch self {
        case .licence: "person.text.rectangle"
        case .registration: "doc.text"
        case .insurance: "checkmark.shield"
        case .pollution: "leaf"
        case .other: "doc"
        }
    }
}

enum DocumentSide: String, CaseIterable, Identifiable, Sendable {
    case front, back

    var id: String { rawValue }
    var title: String { self == .front ? "Front" : "Back" }
}

/// Pictures of the rider's papers. They stay on this phone, are left out of backups, and iOS keeps
/// them encrypted whenever the phone is locked.
@MainActor
@Observable
final class BikeDocumentStore {
    private(set) var saved: Set<String> = []
    private(set) var problem: String?
    @ObservationIgnored private let directory: URL

    init(directory: URL = StorageLocation.standard.appendingPathComponent("Documents", isDirectory: true)) {
        self.directory = directory
        refresh()
    }

    func has(_ document: BikeDocument, _ side: DocumentSide) -> Bool { saved.contains(Self.name(document, side)) }

    func sides(of document: BikeDocument) -> [DocumentSide] { DocumentSide.allCases.filter { has(document, $0) } }

    func url(_ document: BikeDocument, _ side: DocumentSide) -> URL {
        directory.appendingPathComponent(Self.name(document, side))
    }

    func data(_ document: BikeDocument, _ side: DocumentSide) -> Data? { try? Data(contentsOf: url(document, side)) }

    @discardableResult
    func save(_ jpeg: Data, as document: BikeDocument, _ side: DocumentSide) -> Bool {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            var target = url(document, side)
            try jpeg.write(to: target, options: [.atomic, .completeFileProtection])
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try target.setResourceValues(values)
            problem = nil
        } catch {
            problem = "The document couldn't be saved."
        }
        refresh()
        return problem == nil
    }

    func delete(_ document: BikeDocument, _ side: DocumentSide) {
        do {
            try FileManager.default.removeItem(at: url(document, side))
            problem = nil
        } catch {
            problem = "The document couldn't be deleted."
        }
        refresh()
    }

    private func refresh() {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        saved = Set(files.filter { $0.hasSuffix(".jpg") })
    }

    private static func name(_ document: BikeDocument, _ side: DocumentSide) -> String {
        "\(document.rawValue)-\(side.rawValue).jpg"
    }
}
