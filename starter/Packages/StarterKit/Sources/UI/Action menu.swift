import SwiftUI

/// A keyboard menu in a popover: ↑↓ move, Return performs, ← or Esc closes, a
/// click performs. A real `NSMenu` would do this for free, but SwiftUI cannot
/// open one from a key press; a list in a popover is the nearest thing that
/// takes focus reliably. See `docs/keyboard.md`.
public struct ActionMenu: View {
    public struct Entry: Identifiable {
        public let id: String
        let title: String
        let systemImage: String
        var isDestructive = false
        let perform: () -> Void

        public init(
            id: String, title: String, systemImage: String, isDestructive: Bool = false,
            perform: @escaping () -> Void
        ) {
            self.id = id
            self.title = title
            self.systemImage = systemImage
            self.isDestructive = isDestructive
            self.perform = perform
        }
    }

    let entries: [Entry]
    let close: () -> Void

    public init(entries: [Entry], close: @escaping () -> Void) {
        self.entries = entries
        self.close = close
    }

    @State
    private var highlighted: Entry.ID?
    @FocusState
    private var isFocused: Bool

    public var body: some View {
        List(entries, selection: $highlighted) { entry in
            Label(entry.title, systemImage: entry.systemImage).foregroundStyle(
                entry.isDestructive ? AnyShapeStyle(.red) : AnyShapeStyle(.primary)
            ).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect).onTapGesture {
                entry.perform()
            }
        }.listStyle(.plain).scrollDisabled(true).scrollContentBackground(.hidden).frame(
            width: 230, height: CGFloat(entries.count) * 28 + 10
        ).focused($isFocused).defaultFocus($isFocused, true).onAppear {
            highlighted = entries.first?.id
        }.onKeyPress(.return) {
            entries.first { $0.id == highlighted }?.perform()
            return .handled
        }.onKeyPress(.leftArrow) {
            close()
            return .handled
        }
    }
}

extension View {
    /// Offers the action menu beside a row while `anchor` is that row.
    public func actionMenu<Row: Hashable>(
        at row: Row, anchor: Binding<Row?>, @ViewBuilder menu: @escaping () -> ActionMenu
    ) -> some View { modifier(ActionMenuPopover(row: row, anchor: anchor, menu: menu)) }
}

/// A modifier of its own, to keep the popover's type inside this module.
/// Without that, a release build does not link (`docs/gotchas.md`).
private struct ActionMenuPopover<Row: Hashable>: ViewModifier {
    let row: Row
    @Binding
    var anchor: Row?
    @ViewBuilder
    let menu: () -> ActionMenu

    func body(content: Content) -> some View {
        content.popover(isPresented: $anchor[is: row], arrowEdge: .trailing, content: menu)
    }
}

extension Optional where Wrapped: Hashable {
    /// Whether this is `value`. Setting it to false clears it, unless another
    /// value has taken its place.
    fileprivate subscript(is value: Wrapped) -> Bool {
        get { self == value }
        set { if !newValue, self == value { self = nil } }
    }
}
