import SwiftUI

enum ThreadDetailInitialDestination: Hashable {
    case replies
}

/// Identity of a thread shown in the trailing detail column of the
/// regular-width reader layout.
struct ReaderSplitThreadRoute: Hashable {
    let threadID: Int64
    let forumID: Int64?
    let initialPostID: UInt64?
    let initialDestination: ThreadDetailInitialDestination?
    let ownThreadDeletionTarget: OwnThreadDeletionTarget?
    let mainPostFallback: ThreadMainPostFallback?

    init(
        threadID: Int64,
        forumID: Int64?,
        initialPostID: UInt64? = nil,
        initialDestination: ThreadDetailInitialDestination? = nil,
        ownThreadDeletionTarget: OwnThreadDeletionTarget? = nil,
        mainPostFallback: ThreadMainPostFallback? = nil
    ) {
        self.threadID = threadID
        self.forumID = forumID
        self.initialPostID = initialPostID
        self.initialDestination = initialDestination
        self.ownThreadDeletionTarget = ownThreadDeletionTarget
        self.mainPostFallback = mainPostFallback
    }
}

/// Action injected into the leading column of `ReaderSplitLayout`. Thread
/// lists that find it hand thread opens to the shared detail column instead
/// of pushing onto their local stack. The detail column deliberately leaves
/// it unset so lists pushed inside the detail column keep plain pushes.
struct ReaderSplitOpenThreadAction {
    let open: (ReaderSplitThreadRoute) -> Void

    func callAsFunction(_ route: ReaderSplitThreadRoute) {
        open(route)
    }
}

private struct ReaderSplitOpenThreadKey: EnvironmentKey {
    static let defaultValue: ReaderSplitOpenThreadAction? = nil
}

private struct ReaderSplitListColumnKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    @Entry var readerPrefersSingleColumn = false

    var readerLayoutSizeClass: UserInterfaceSizeClass? {
        readerPrefersSingleColumn ? .compact : horizontalSizeClass
    }

    var readerSplitOpenThread: ReaderSplitOpenThreadAction? {
        get { self[ReaderSplitOpenThreadKey.self] }
        set { self[ReaderSplitOpenThreadKey.self] = newValue }
    }

    var isReaderSplitListColumn: Bool {
        get { self[ReaderSplitListColumnKey.self] }
        set { self[ReaderSplitListColumnKey.self] = newValue }
    }

    var readerVerticalBarEdges: Edge.Set {
        #if canImport(SwiftUI, _version: 8.1)
        if #available(iOS 27.1, *) {
            if toolbarVerticalEdge == .leading { return .leading }
            if toolbarVerticalEdge == .trailing { return .trailing }
        }
        #endif
        return []
    }

    var readerUsesVerticalBar: Bool {
        !readerVerticalBarEdges.isEmpty
    }
}

extension View {
    @ViewBuilder
    func readerViewport(onPhone: Bool) -> some View {
        if onPhone {
            modifier(ReaderPhoneViewport())
        } else {
            self
        }
    }

    func readerContentUnderVerticalBar() -> some View {
        modifier(ReaderContentUnderVerticalBar())
    }
}

private struct ReaderPhoneViewport: ViewModifier {
    @State private var isLandscape = false

    func body(content: Content) -> some View {
        content
            .environment(\.readerPrefersSingleColumn, !isLandscape)
            .background {
                // Measure past the keyboard without changing how the content avoids it.
                Color.clear
                    .onGeometryChange(for: Bool.self) { proxy in
                        proxy.size.width > proxy.size.height
                    } action: { isLandscape = $0 }
                    .ignoresSafeArea(.keyboard, edges: .bottom)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}

private struct ReaderContentUnderVerticalBar: ViewModifier {
    @Environment(\.readerVerticalBarEdges) private var barEdges
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.readerCardLayout) private var layout
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @ViewBuilder
    func body(content: Content) -> some View {
        if horizontalSizeClass == .compact, layout == .standard, !reduceTransparency, !barEdges.isEmpty {
            GeometryReader { proxy in
                // Only control rows use the original inset; text and media scroll under the bar.
                content
                    .environment(\.readerBarSafeArea, EdgeInsets(
                        top: 0,
                        leading: barEdges.contains(.leading) ? proxy.safeAreaInsets.leading : 0,
                        bottom: 0,
                        trailing: barEdges.contains(.trailing) ? proxy.safeAreaInsets.trailing : 0
                    ))
                    .ignoresSafeArea(.container, edges: barEdges)
            }
        } else {
            content
        }
    }
}

struct ReaderSplitColumnWidthPolicy {
    let minimumList: CGFloat
    let preferredList: CGFloat
    let maximumList: CGFloat
    let minimumDetail: CGFloat
    let preferredDetail: CGFloat

    init(containerWidth: CGFloat) {
        let width = containerWidth.isFinite && containerWidth > 0 ? containerWidth : 1_000
        // UIKit can restore a dragged portrait width in landscape. Grow the
        // lower bound with the window so the list stays readable on rotation.
        minimumList = min(width * 0.44, max(280, width * 0.37), 520)
        minimumDetail = min(300, width * 0.48)
        maximumList = min(640, width * 0.6, width - minimumDetail)
        // Near-even columns on the Duo inner display, 40% on larger tablets.
        preferredList = min(width * 0.48, max(384, width * 0.4), 560)
        preferredDetail = width - preferredList
    }
}

/// Detail-column resting state before any thread is selected.
struct ReaderSplitDetailPlaceholder: View {
    private var instruction: Text {
        if #available(iOS 26.0, *) {
            return Text("从左侧打开帖子，拖动分隔线可调整两栏宽度。")
        }
        return Text("从左侧列表中打开的帖子会显示在这里。")
    }

    var body: some View {
        CompatibleUnavailableView(
            "选择一个帖子开始阅读",
            systemImage: "text.bubble",
            description: instruction
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TiebaPureTheme.ColorToken.readerGroupedBackground)
        .accessibilityIdentifier("split-detail-placeholder")
    }
}

/// The leading column hosts the tab's stack and opens threads in the shared
/// detail column. Compact windows and phone portrait keep a single stack.
struct ReaderSplitLayout<Route: Hashable, ListColumn: View, DetailRoot: View>: View {
    @Environment(\.readerLayoutSizeClass) private var layoutSizeClass
    @State private var columnVisibility: NavigationSplitViewVisibility = .doubleColumn

    let account: Account?
    @Binding var navigationPath: [Route]
    @Binding var detailPath: [ReaderSplitThreadRoute]
    var openThreadInDetail: ((ReaderSplitThreadRoute) -> Void)?
    var openThreadInCompact: ((ReaderSplitThreadRoute) -> Void)?
    let listColumn: () -> ListColumn
    let detailRoot: (ReaderSplitDetailPlaceholder) -> DetailRoot

    init(
        account: Account?,
        navigationPath: Binding<[Route]>,
        detailPath: Binding<[ReaderSplitThreadRoute]>,
        openThreadInDetail: ((ReaderSplitThreadRoute) -> Void)? = nil,
        openThreadInCompact: ((ReaderSplitThreadRoute) -> Void)? = nil,
        @ViewBuilder listColumn: @escaping () -> ListColumn,
        detailRoot: @escaping (ReaderSplitDetailPlaceholder) -> DetailRoot
    ) {
        self.account = account
        _navigationPath = navigationPath
        _detailPath = detailPath
        self.openThreadInDetail = openThreadInDetail
        self.openThreadInCompact = openThreadInCompact
        self.listColumn = listColumn
        self.detailRoot = detailRoot
    }

    var body: some View {
        if layoutSizeClass == .regular {
            GeometryReader { geometry in
                splitNavigation(containerWidth: geometry.size.width)
            }
        } else {
            compactNavigation
        }
    }

    private func splitNavigation(containerWidth: CGFloat) -> some View {
        let widths = ReaderSplitColumnWidthPolicy(containerWidth: containerWidth)
        return NavigationSplitView(columnVisibility: $columnVisibility) {
            splitListStack
                .overlay(alignment: .trailing) {
                    if #available(iOS 26.0, *) {
                        columnSeparator
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .modifier(ReaderSplitWidthFeedback(containerWidth: containerWidth))
                            .allowsHitTesting(false)
                    } else {
                        columnSeparator
                    }
                }
                .navigationSplitViewColumnWidth(
                    min: widths.minimumList,
                    ideal: widths.preferredList,
                    max: widths.maximumList
                )
                .environment(\.isReaderSplitListColumn, true)
                .environment(\.readerSplitOpenThread, ReaderSplitOpenThreadAction(open: resolvedOpenThread))
        } detail: {
            NavigationStack(path: $detailPath) {
                detailRoot(ReaderSplitDetailPlaceholder())
                    .navigationDestination(for: ReaderSplitThreadRoute.self) { route in
                        ThreadDetailView(
                            account: account,
                            threadID: route.threadID,
                            forumID: route.forumID,
                            initialPostID: route.initialPostID,
                            initialDestination: route.initialDestination,
                            ownThreadDeletionTarget: route.ownThreadDeletionTarget,
                            mainPostFallback: route.mainPostFallback
                        )
                        // Replacing the selection must never reuse the
                        // previous thread's loaded state.
                        .id(route)
                    }
            }
            .navigationSplitViewColumnWidth(min: widths.minimumDetail, ideal: widths.preferredDetail)
        }
        .navigationSplitViewStyle(.balanced)
        .environment(\.readerCardLayout, .split)
    }

    // Only mark the draggable boundary. The native separator still owns drag
    // gestures, pointer feedback and layout around an active hinge.
    private var columnSeparator: some View {
        ZStack(alignment: .trailing) {
            Rectangle()
                .fill(TiebaPureTheme.ColorToken.readerSeparator)
                .frame(width: 0.5)
            if #available(iOS 26.0, *) {
                Capsule()
                    .fill(Color(uiColor: .systemGray))
                    .frame(width: 4, height: 36)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var splitListStack: some View {
        NavigationStack(path: $navigationPath) {
            listColumn()
        }
    }

    private var compactNavigation: some View {
        NavigationStack(path: $navigationPath) {
            listColumn()
        }
        // The parent owns nested thread opens so the selection can move between layouts.
        .environment(\.readerSplitOpenThread, compactOpenThreadAction)
    }

    private var resolvedOpenThread: (ReaderSplitThreadRoute) -> Void {
        openThreadInDetail ?? { route in detailPath = [route] }
    }

    private var compactOpenThreadAction: ReaderSplitOpenThreadAction? {
        openThreadInCompact.map { ReaderSplitOpenThreadAction(open: $0) }
    }
}

@available(iOS 26.0, *)
private struct ReaderSplitWidthFeedback: ViewModifier {
    private struct Widths: Equatable {
        let list: CGFloat
        let total: CGFloat

        var fraction: Double { Double(list / total) }
    }

    let containerWidth: CGFloat
    @State private var resize: Widths?

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .trailing) {
                if let resize {
                    Text("左栏 \(resize.fraction, format: .percent.precision(.fractionLength(0)))")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .padding(.horizontal, TiebaPureTheme.Spacing.xs)
                        .padding(.vertical, TiebaPureTheme.Spacing.xxs)
                        .background(.regularMaterial, in: Capsule())
                        .padding(.trailing, TiebaPureTheme.Spacing.sm)
                        .offset(y: -32)
                        .accessibilityIdentifier("reader-list-width-percentage")
                }
            }
            .onGeometryChange(for: Widths.self) { proxy in
                Widths(list: proxy.size.width, total: containerWidth)
            } action: { previous, current in
                if previous.total != current.total {
                    resize = nil
                } else if previous.list > 0, current.list > 0, current.list < current.total,
                          abs(previous.list - current.list) >= 0.5 {
                    resize = current
                }
            }
            .task(id: resize) {
                guard resize != nil else { return }
                try? await Task.sleep(for: .milliseconds(1_800))
                guard !Task.isCancelled else { return }
                resize = nil
            }
    }
}

extension ReaderSplitLayout where DetailRoot == ReaderSplitDetailPlaceholder {
    init(
        account: Account?,
        navigationPath: Binding<[Route]>,
        detailPath: Binding<[ReaderSplitThreadRoute]>,
        openThreadInDetail: ((ReaderSplitThreadRoute) -> Void)? = nil,
        openThreadInCompact: ((ReaderSplitThreadRoute) -> Void)? = nil,
        @ViewBuilder listColumn: @escaping () -> ListColumn
    ) {
        self.init(
            account: account,
            navigationPath: navigationPath,
            detailPath: detailPath,
            openThreadInDetail: openThreadInDetail,
            openThreadInCompact: openThreadInCompact,
            listColumn: listColumn,
            detailRoot: { $0 }
        )
    }
}
