import SwiftUI

/// Asks for a new name on behalf of a row in a list. The keyboard makes the list shorter, which can
/// remove the row that asked, and a question attached to that row would close with it.
@MainActor @Observable
final class NameQuestion {
    fileprivate var title = ""
    fileprivate var name = ""
    fileprivate var isAsking = false
    @ObservationIgnored fileprivate var save: (String) -> Void = { _ in }

    func ask(_ title: String, current: String, save: @escaping (String) -> Void) {
        self.title = title
        self.save = save
        name = current
        isAsking = true
    }
}

private struct NameQuestionHost: ViewModifier {
    @State private var question = NameQuestion()

    func body(content: Content) -> some View {
        content
            .environment(question)
            .alert(question.title, isPresented: $question.isAsking) {
                TextField("Name", text: $question.name)
                Button("Save") { question.save(question.name) }
                Button("Cancel", role: .cancel) {}
            }
    }
}

extension View {
    /// Lets the rows inside ask through `NameQuestion`. Belongs on the list, not on a row.
    func asksForNames() -> some View { modifier(NameQuestionHost()) }
}
