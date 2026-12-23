import SwiftUI

enum ReaderCardLayout {
    case standard
    case split

    static let spacing = TiebaPureTheme.Spacing.xs

    var margin: CGFloat {
        self == .split ? TiebaPureTheme.Spacing.xs : TiebaPureTheme.Spacing.sm
    }

    var contentInset: CGFloat {
        self == .split ? TiebaPureTheme.Spacing.sm : TiebaPureTheme.Spacing.md
    }
}

extension EnvironmentValues {
    @Entry var readerCardLayout: ReaderCardLayout = .standard
    @Entry var readerBarSafeArea = EdgeInsets()
}

/// Keep the gaps outside the cards, including between lazy section headers
/// and their rows, so scroll anchors and tap targets follow the content.
struct ReaderCardStack<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        LazyVStack(spacing: ReaderCardLayout.spacing, content: content)
            .readerCardMargins()
    }
}

extension View {
    func readerCardSurface() -> some View {
        modifier(ReaderCardSurface())
    }

    func readerCardMargins(vertical: CGFloat = ReaderCardLayout.spacing) -> some View {
        modifier(ReaderCardMargins(vertical: vertical))
    }

    func readerCardControlPadding(_ inset: CGFloat) -> some View {
        padding(.horizontal, inset)
            .modifier(ReaderCardControlClearance(existingInset: inset))
    }

    func readerCardControlsClearOfBar() -> some View {
        modifier(ReaderCardControlClearance(existingInset: nil))
    }

    /// Keep a fixed action aligned to the scroll cards without putting a bar
    /// or a separator over the neighboring pane. Only the bottom can bleed.
    func readerDock() -> some View {
        readerCardMargins()
            .frame(maxWidth: .infinity)
            .background(TiebaPureTheme.ColorToken.readerGroupedBackground, ignoresSafeAreaEdges: .bottom)
    }

    /// A native List row with card chrome. The List still owns editing,
    /// selection indicators, navigation accessories and swipe actions.
    func readerListCard() -> some View {
        modifier(ReaderListCard())
    }

    func readerFieldSurface(isFocused: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: TiebaPureTheme.Radius.media, style: .continuous)
        return background(TiebaPureTheme.ColorToken.readerTertiarySurface, in: shape)
            .overlay {
                shape.strokeBorder(
                    isFocused ? TiebaPureTheme.ColorToken.primaryAccent.opacity(0.75) : TiebaPureTheme.ColorToken.readerCardOutline,
                    lineWidth: isFocused ? 1 : 0.5
                )
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
    }

    /// Use the same canvas for native forms without replacing their controls
    /// or their swipe/delete behavior.
    @ViewBuilder
    func readerSettingsSurface() -> some View {
        let form = scrollContentBackground(.hidden)
            .background(TiebaPureTheme.ColorToken.readerGroupedBackground)
        if #available(iOS 17.0, *) {
            form.listSectionSpacing(.compact)
        } else {
            form
        }
    }
}

private struct ReaderCardMargins: ViewModifier {
    @Environment(\.readerCardLayout) private var layout
    let vertical: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, layout.margin)
            .padding(.vertical, vertical)
            .readableWidth()
    }
}

private struct ReaderCardControlClearance: ViewModifier {
    @Environment(\.readerCardLayout) private var layout
    @Environment(\.readerBarSafeArea) private var barSafeArea
    let existingInset: CGFloat?

    func body(content: Content) -> some View {
        let paddedEdge = layout.margin + (existingInset ?? layout.contentInset)
        return content.padding(EdgeInsets(
            top: 0,
            leading: max(0, barSafeArea.leading - paddedEdge),
            bottom: 0,
            trailing: max(0, barSafeArea.trailing - paddedEdge)
        ))
    }
}

private struct ReaderListCard: ViewModifier {
    @Environment(\.readerCardLayout) private var layout

    func body(content: Content) -> some View {
        let gutter = ReaderCardLayout.spacing / 2
        let inset = layout.margin + layout.contentInset
        return content
            .listRowInsets(EdgeInsets(top: gutter + 4, leading: inset, bottom: gutter + 4, trailing: inset))
            .listRowSeparator(.hidden)
            .listRowBackground(
                Color.clear
                    .readerCardSurface()
                    .padding(.horizontal, layout.margin)
                    .padding(.vertical, gutter)
            )
    }
}

private struct ReaderCardSurface: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: TiebaPureTheme.Radius.card, style: .continuous)
        return content
            .background(TiebaPureTheme.ColorToken.readerSecondarySurface, in: shape)
            .overlay {
                shape.strokeBorder(
                    TiebaPureTheme.ColorToken.readerCardOutline,
                    lineWidth: contrast == .increased ? 1 : 0.5
                )
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
    }
}

struct ReaderCard<Content: View>: View {
    @Environment(\.readerCardLayout) private var layout
    private let contentBottomPadding: CGFloat
    private let action: (() -> Void)?
    private let content: Content

    init(
        contentBottomPadding: CGFloat = TiebaPureTheme.Spacing.sm,
        action: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.contentBottomPadding = contentBottomPadding
        self.action = action
        self.content = content()
    }

    var body: some View {
        if let action {
            Button(action: action) {
                cardContent
            }
            .buttonStyle(.plain)
        } else {
            cardContent
        }
    }

    private var cardContent: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, layout.contentInset)
            .padding(.top, TiebaPureTheme.Spacing.xs)
            .padding(.bottom, contentBottomPadding)
            .contentShape(Rectangle())
            .readerCardSurface()
    }
}
