import SwiftUI

/// Rename and Delete for a moment, the same from the sidebar and from the page's title.
private struct MomentDialogs: ViewModifier {
    @EnvironmentObject private var store: EchoesStore
    @Binding var renaming: ConversationThread?
    @Binding var deleting: ConversationThread?
    @State private var title = ""

    func body(content: Content) -> some View {
        content
            .alert("Rename moment", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } }),
                   presenting: renaming) { moment in
                TextField("Title", text: $title)
                Button("Cancel", role: .cancel) {}
                Button("Save") { store.renameConversation(moment.id, title: title) }
            }
            .onChange(of: renaming?.id) { _, _ in title = renaming?.title ?? "" }
            .confirmationDialog("Delete this moment?",
                                isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                                titleVisibility: .visible, presenting: deleting) { moment in
                // If the open moment is deleted the store shows a blank page, not another moment.
                Button("Delete", role: .destructive) { store.deleteConversation(moment.id) }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("It will disappear from all your devices. Kept songs stay.")
            }
    }
}

extension View {
    func momentDialogs(renaming: Binding<ConversationThread?>, deleting: Binding<ConversationThread?>) -> some View {
        modifier(MomentDialogs(renaming: renaming, deleting: deleting))
    }
}
