import SwiftUI

struct ForumHubView: View {
    private static let recentPreviewCount = 4

    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    let account: Account?

    @EnvironmentObject private var signCoordinator: ForumSignCoordinator
    @ObservedObject private var recentStore = RecentForumStore.shared
    @ObservedObject private var blocklistStore = BlocklistStore.shared
    @State private var followedForums: [Forum] = []
    @State private var isLoadingFollowed = false
    @State private var didLoadFollowed = false
    @State private var followedError: String?
    @State private var forumInput = ""
    @FocusState private var isForumFieldFocused: Bool
    @State private var navigationPath: [ForumHubNavigationRoute] = []
    @State private var splitDetailPath: [ReaderSplitThreadRoute] = []
    @State private var requestGeneration = 0
    @State private var loadTask: Task<[Forum], Error>?
    @State private var showsAllRecentForums = false
    @State private var isManagingRecentForums = false
    @State private var showsClearRecentConfirmation = false
    @State private var showsRecentStorageError = false
    @State private var signSummaryMessage: String?

    var body: some View {
        ReaderSplitLayout(
            account: account,
            navigationPath: $navigationPath,
            detailPath: $splitDetailPath,
            openThreadInDetail: { route in
                splitDetailPath = [route]
            },
            openThreadInCompact: { route in
                openThreadFromForum(route)
            },
            listColumn: { hubColumn }
        )
        .toolbar(.visible, for: .tabBar)
        .onChange(of: horizontalSizeClass) { sizeClass in
            bridgeDetailForSizeClassChange(to: sizeClass)
        }
    }

    private var hubCards: some View {
        let recentForums = visibleRecentForums
        let followedForums = visibleFollowedForums
        return ReaderCardStack {
            forumEntryCard

            if !recentForums.isEmpty {
                recentForumsCard(recentForums)
            }

            ForumHubCard {
                if let account {
                    if isLoadingFollowed && didLoadFollowed == false {
                        ProgressView()
                            .accessibilityLabel("正在加载关注贴吧")
                    } else if let followedError, followedForums.isEmpty {
                        VStack(alignment: .leading, spacing: TiebaPureTheme.Spacing.xs) {
                            Text("加载失败")
                                .font(.body.weight(.semibold))
                            Text(followedError)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            Button("重试") {
                                Task { await loadFollowed(account: account) }
                            }
                            .buttonStyle(.bordered)
                            .minTouchTarget()
                            .accessibilityHint("重新加载关注贴吧")
                        }
                    } else if followedForums.isEmpty {
                        Text("没有关注贴吧")
                            .foregroundStyle(.secondary)
                    } else {
                        if let followedError {
                            InlineLoadErrorView(message: followedError) {
                                Task { await loadFollowed(account: account) }
                            }
                        }
                        ForumTileGrid(
                            tiles: followedForums.map { forum in
                                ForumTile(
                                    id: "\(forum.id)-\(forum.name)",
                                    title: forum.displayName,
                                    avatarURL: forum.avatarURL,
                                    forum: forum
                                )
                            },
                            onOpen: openForum,
                            onDelete: nil
                        )
                    }
                } else {
                    Text("登录后显示关注的贴吧")
                        .foregroundStyle(.secondary)
                }
            } header: {
                ForumHubSectionHeader(title: "关注贴吧", symbol: "star", count: followedForums.count) {
                    if account != nil, !followedForums.isEmpty {
                        if signCoordinator.isRunning {
                            ProgressView()
                                .controlSize(.small)
                                .minTouchTarget()
                                .accessibilityLabel("正在签到")
                        } else {
                            sectionAction("一键签到", symbol: "checkmark.circle") {
                                startSignAllFollowedForums()
                            }
                            .accessibilityLabel("为关注的贴吧签到")
                            .accessibilityIdentifier("forum-hub-sign-all")
                        }
                    }
                }
            }
        }
    }

    private var forumEntryCard: some View {
        let canOpen = !forumInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return ForumHubCard {
            HStack(spacing: TiebaPureTheme.Spacing.xs) {
                TextField("输入吧名", text: $forumInput)
                    .focused($isForumFieldFocused)
                    .frame(minHeight: 44)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .onSubmit { openForum(named: forumInput) }

                Button {
                    openForum(named: forumInput)
                } label: {
                    Image(systemName: "arrow.forward")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(canOpen ? TiebaPureTheme.ColorToken.primaryAccent : Color.secondary)
                        .frame(width: 28, height: 28)
                        .background(
                            canOpen ? TiebaPureTheme.ColorToken.primaryAccent.opacity(0.12) : .clear,
                            in: RoundedRectangle(cornerRadius: TiebaPureTheme.Radius.media)
                        )
                        .minTouchTarget()
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!canOpen)
                .accessibilityLabel("进入贴吧")
            }
            .padding(.leading, TiebaPureTheme.Spacing.sm)
            .readerFieldSurface(isFocused: isForumFieldFocused)
        } header: {
            ForumHubSectionHeader(title: "打开贴吧", symbol: "magnifyingglass", count: 0) {
                EmptyView()
            }
        }
    }

    private func recentForumsCard(_ forums: [RecentForum]) -> some View {
        let limit = isManagingRecentForums || showsAllRecentForums ? forums.count : Self.recentPreviewCount
        return ForumHubCard {
            ForumTileGrid(
                tiles: forums.prefix(limit).map { recent in
                    ForumTile(id: recent.id, title: recent.displayName, avatarURL: recent.avatarURL, forum: recent.forum)
                },
                onOpen: openForum,
                onDelete: isManagingRecentForums ? { id in removeRecentForums(ids: [id]) } : nil
            )
        } header: {
            ForumHubSectionHeader(title: "最近浏览", symbol: "clock", count: forums.count) {
                HStack(spacing: TiebaPureTheme.Spacing.xs) {
                    if isManagingRecentForums {
                        sectionAction("清空", role: .destructive) {
                            showsClearRecentConfirmation = true
                        }
                        .accessibilityLabel("清空最近浏览的贴吧")
                        .accessibilityIdentifier("forum-hub-recent-clear")

                        sectionAction("完成") {
                            isManagingRecentForums = false
                        }
                        .accessibilityIdentifier("forum-hub-recent-manage-done")
                    } else {
                        if forums.count > Self.recentPreviewCount {
                            sectionAction(showsAllRecentForums ? "收起" : "全部") {
                                showsAllRecentForums.toggle()
                            }
                            .accessibilityLabel(showsAllRecentForums ? "收起最近浏览的贴吧" : "查看全部最近浏览的贴吧")
                            .accessibilityIdentifier("forum-hub-recent-toggle")
                        }
                        sectionAction("管理") {
                            isManagingRecentForums = true
                        }
                        .accessibilityLabel("管理最近浏览的贴吧")
                        .accessibilityIdentifier("forum-hub-recent-manage")
                    }
                }
            }
        }
    }

    private func sectionAction(
        _ title: LocalizedStringKey,
        symbol: String? = nil,
        role: ButtonRole? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(role: role, action: action) {
            HStack(spacing: TiebaPureTheme.Spacing.xxs) {
                if let symbol {
                    Image(systemName: symbol)
                        .accessibilityHidden(true)
                }
                Text(title)
            }
            .font(.footnote.weight(.medium))
            .foregroundStyle(role == .destructive ? Color.red : TiebaPureTheme.ColorToken.primaryAccent)
            .minTouchTarget()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var hubColumn: some View {
        ScrollView {
            hubCards
        }
        .scrollBounceBehavior(.always, axes: .vertical)
        .scrollDismissesKeyboard(.interactively)
        .accessibilityIdentifier("forum-hub-list")
        .shortPullRefresh(
            isEnabled: isLoadingFollowed == false,
            surface: .grouped,
            accessibilityIdentifier: "forum-hub-refresh-animation"
        ) {
            recentStore.reload()
            if let account {
                await loadFollowed(account: account)
            }
        }
        .background(TiebaPureTheme.ColorToken.readerGroupedBackground)
        .navigationTitle("进吧")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            "清空最近浏览的贴吧？",
            isPresented: $showsClearRecentConfirmation,
            titleVisibility: .visible
        ) {
            Button("清空", role: .destructive, action: clearRecentForums)
            Button("取消", role: .cancel) {}
        } message: {
            Text("只会清除本机记录，不影响你关注的贴吧。")
        }
        .alert("无法更新最近浏览", isPresented: $showsRecentStorageError) {
            Button("好", role: .cancel) {}
        } message: {
            Text("本机存储暂时不可用，请稍后再试。")
        }
        .alert("签到", isPresented: signSummaryIsPresented) {
            Button("好", role: .cancel) { signSummaryMessage = nil }
        } message: {
            Text(signSummaryMessage ?? "")
        }
        .interactiveNavigationPopRevealSource()
        .task {
            guard let account, didLoadFollowed == false else { return }
            await loadFollowed(account: account)
        }
        .onChange(of: account?.sessionIdentity) { _ in
            requestGeneration += 1
            loadTask?.cancel()
            followedForums = []
            followedError = nil
            didLoadFollowed = false
            isLoadingFollowed = false
            navigationPath = []
            splitDetailPath = []
            if let account {
                Task { await loadFollowed(account: account) }
            }
        }
        .onReceive(environment.socialRelationshipState.forumFollowDidChange) { change in
            applyForumFollowChange(change)
        }
        .onDisappear {
            loadTask?.cancel()
            requestGeneration += 1
            isLoadingFollowed = false
        }
        .navigationDestination(for: ForumHubNavigationRoute.self) { route in
            switch route {
            case let .forum(forumRoute):
                ForumThreadsView(
                    account: account,
                    forum: forumRoute.forum,
                    openThreadInParent: openThreadFromForum,
                    openSearchInParent: openSearchFromForum,
                    openUserInParent: { user in
                        openUser(user, sourceThreadID: nil)
                    }
                )
            case let .thread(threadRoute):
                ThreadDetailView(
                    account: account,
                    threadID: threadRoute.threadID,
                    forumID: threadRoute.forumID,
                    initialPostID: threadRoute.initialPostID,
                    initialDestination: threadRoute.initialDestination,
                    ownThreadDeletionTarget: threadRoute.ownThreadDeletionTarget,
                    openSearchInParent: { scope in
                        openSearch(scope)
                    },
                    openUserInParent: { user in
                        openUser(user, sourceThreadID: threadRoute.threadID)
                    },
                    openForumInParent: openForum
                )
                .id(threadRoute)
            case let .search(searchRoute):
                SearchResultsView(
                    account: account,
                    scope: .forum(searchRoute.forum.forum),
                    initialKeyword: searchRoute.keyword,
                    openThreadInParent: { route in
                        openThreadFromForum(
                            ReaderSplitThreadRoute(
                                threadID: route.threadID,
                                forumID: route.forumID,
                                initialPostID: route.postID
                            )
                        )
                    },
                    openForumInParent: openForum,
                    openUserInParent: { user in
                        openUser(user, sourceThreadID: nil)
                    }
                )
            case let .user(user, sourceThreadID):
                UserProfileView(
                    account: account,
                    user: user,
                    sourceThreadID: sourceThreadID,
                    onReturnToSourceThread: {
                        removeNavigationRouteIfCurrent(route)
                    },
                    openThreadInParent: openThreadFromForum,
                    openForumInParent: openForum
                )
            }
        }
    }

    private var signSummaryIsPresented: Binding<Bool> {
        Binding(
            get: { signSummaryMessage != nil },
            set: { isPresented in
                if isPresented == false { signSummaryMessage = nil }
            }
        )
    }

    private func startSignAllFollowedForums() {
        guard let account, signCoordinator.isRunning == false else { return }
        Task {
            let summary = await signCoordinator.signAllFollowedForums(account: account)
            signSummaryMessage = signCoordinator.lastError
                ?? ForumSignSummaryText.message(for: summary)
            // A check-in changes the level and rank shown next to each forum.
            await loadFollowed(account: account)
        }
    }

    private var visibleRecentForums: [RecentForum] {
        recentStore.items.filter { TiebaContentFilter.shouldKeep(forum: $0.forum) }
    }

    private func removeRecentForums(ids: Set<String>) {
        guard ids.isEmpty == false else { return }
        if recentStore.remove(ids: ids) == false {
            showsRecentStorageError = true
            return
        }
        // The section disappears with its last tile, taking the done button
        // with it, so managing has to end here rather than on the next tap.
        if visibleRecentForums.isEmpty {
            isManagingRecentForums = false
            showsAllRecentForums = false
        }
    }

    private func clearRecentForums() {
        if recentStore.clear() == false {
            showsRecentStorageError = true
            return
        }
        isManagingRecentForums = false
        showsAllRecentForums = false
    }

    private var visibleFollowedForums: [Forum] {
        followedForums.filter(TiebaContentFilter.shouldKeep(forum:))
    }

    private func bridgeDetailForSizeClassChange(to sizeClass: UserInterfaceSizeClass?) {
        let bridged = ForumHubSplitDetailBridgePolicy.state(
            changingTo: sizeClass,
            navigationPath: navigationPath,
            splitDetail: splitDetailPath.last
        )
        navigationPath = bridged.navigationPath
        splitDetailPath = bridged.splitDetail.map { [$0] } ?? []
    }

    private func openThreadFromForum(_ route: ReaderSplitThreadRoute) {
        if horizontalSizeClass == .regular {
            splitDetailPath = [route]
        } else {
            navigationPath.append(.thread(route))
        }
    }

    private func openSearchFromForum(_ route: ForumSearchLaunchRoute) {
        openSearch(route.scope, keyword: route.keyword)
    }

    private func openSearch(_ scope: SearchScope, keyword: String = "") {
        guard let route = ForumHubSearchRoutePolicy.route(
            scope: scope,
            keyword: keyword,
            navigationPath: navigationPath
        ) else { return }
        navigationPath.append(.search(route))
    }

    private func openUser(_ user: UserSummary, sourceThreadID: Int64?) {
        navigationPath.append(.user(user: user, sourceThreadID: sourceThreadID))
    }

    private func removeNavigationRouteIfCurrent(_ route: ForumHubNavigationRoute) {
        guard navigationPath.last == route else { return }
        navigationPath.removeLast()
    }

    private func openForum(named name: String) {
        guard let route = ForumHubRoutePolicy.route(forInput: name) else { return }
        openForum(route.forum)
    }

    private func openForum(_ forum: Forum) {
        guard ForumHubTapPolicy.destination(for: .rowBackground) == .forum else { return }
        recentStore.save(forum)
        navigationPath.append(.forum(ForumHubRoutePolicy.route(for: forum)))
    }

    private func loadFollowed(account: Account) async {
        loadTask?.cancel()
        requestGeneration += 1
        let generation = requestGeneration
        let accountID = account.id
        let requestedSession = account.sessionIdentity
        isLoadingFollowed = true
        followedError = nil

        do {
            let task = Task { try await environment.api.followedForums(account: account) }
            loadTask = task
            let loaded = try await task.value
            guard generation == requestGeneration,
                  requestedSession == self.account?.sessionIdentity else { return }
            followedForums = environment.socialRelationshipState.reconciledFollowedForums(
                accountID: accountID,
                loaded: loaded
            )
            environment.socialRelationshipState.seedFollowedForums(
                accountID: accountID,
                forums: followedForums
            )
        } catch is CancellationError {
            guard generation == requestGeneration,
                  requestedSession == self.account?.sessionIdentity else { return }
            loadTask = nil
            isLoadingFollowed = false
            return
        } catch {
            guard generation == requestGeneration,
                  requestedSession == self.account?.sessionIdentity else { return }
            followedError = ReaderErrorMessage.message(for: error)
        }
        guard generation == requestGeneration,
              requestedSession == self.account?.sessionIdentity else { return }
        loadTask = nil
        isLoadingFollowed = false
        didLoadFollowed = true
    }

    private func applyForumFollowChange(_ change: ForumFollowChange) {
        guard change.accountID == account?.id else { return }
        if change.isFollowed {
            if let index = followedForums.firstIndex(where: {
                SocialRelationshipState.sameForum($0, change.forum)
            }) {
                followedForums[index] = change.forum
            } else {
                followedForums.insert(change.forum, at: 0)
            }
        } else {
            followedForums.removeAll {
                SocialRelationshipState.sameForum($0, change.forum)
            }
        }
        didLoadFollowed = true
        followedError = nil
    }

    private func forumMetadata(_ forum: Forum) -> String {
        [
            forum.threadCount > 0 ? "\(forum.threadCount)个帖子" : "",
            forum.memberCount > 0 ? "\(forum.memberCount)位吧友" : ""
        ]
        .filter { $0.isEmpty == false }
        .joined(separator: " · ")
    }
}

enum ForumHubNavigationRoute: Hashable {
    case forum(ForumHubRoute)
    case thread(ReaderSplitThreadRoute)
    case search(ForumHubSearchRoute)
    case user(user: UserSummary, sourceThreadID: Int64?)
}

struct ForumHubSearchRoute: Hashable {
    let forum: ForumHubRoute
    let keyword: String
}

enum ForumHubSearchRoutePolicy {
    static func route(
        scope: SearchScope,
        keyword: String,
        navigationPath: [ForumHubNavigationRoute]
    ) -> ForumHubSearchRoute? {
        let forumRoute: ForumHubRoute
        switch scope {
        case let .forum(forum):
            forumRoute = ForumHubRoutePolicy.route(for: forum)
        case .global:
            guard let inferredForum = navigationPath.reversed().lazy.compactMap({
                switch $0 {
                case let .forum(route):
                    return route
                case let .search(route):
                    return route.forum
                case .thread, .user:
                    return nil
                }
            }).first else {
                return nil
            }
            forumRoute = inferredForum
        }
        return ForumHubSearchRoute(forum: forumRoute, keyword: keyword)
    }
}

struct ForumHubSplitDetailBridgeState: Equatable {
    var navigationPath: [ForumHubNavigationRoute]
    var splitDetail: ReaderSplitThreadRoute?
}

enum ForumHubSplitDetailBridgePolicy {
    static func state(
        changingTo sizeClass: UserInterfaceSizeClass?,
        navigationPath: [ForumHubNavigationRoute],
        splitDetail: ReaderSplitThreadRoute?
    ) -> ForumHubSplitDetailBridgeState {
        switch sizeClass {
        case .compact:
            guard let splitDetail else {
                return ForumHubSplitDetailBridgeState(
                    navigationPath: navigationPath,
                    splitDetail: nil
                )
            }
            var compactPath = navigationPath
            if compactPath.contains(.thread(splitDetail)) == false {
                compactPath.append(.thread(splitDetail))
            }
            return ForumHubSplitDetailBridgeState(
                navigationPath: compactPath,
                splitDetail: nil
            )
        case .regular:
            guard case let .thread(compactDetail)? = navigationPath.last else {
                return ForumHubSplitDetailBridgeState(
                    navigationPath: navigationPath,
                    splitDetail: splitDetail
                )
            }
            var regularPath = navigationPath
            regularPath.removeLast()
            return ForumHubSplitDetailBridgeState(
                navigationPath: regularPath,
                splitDetail: compactDetail
            )
        default:
            return ForumHubSplitDetailBridgeState(
                navigationPath: navigationPath,
                splitDetail: splitDetail
            )
        }
    }
}

struct ForumHubRoute: Hashable {
    private let forumID: Int64
    private let name: String
    private let displayName: String
    private let avatarURL: URL?
    private let memberCount: Int
    private let threadCount: Int

    init(forum: Forum) {
        forumID = forum.id
        name = forum.name
        displayName = forum.displayName
        avatarURL = forum.avatarURL
        memberCount = forum.memberCount
        threadCount = forum.threadCount
    }

    var forum: Forum {
        Forum(
            id: forumID,
            name: name,
            displayName: displayName,
            avatarURL: avatarURL,
            memberCount: memberCount,
            threadCount: threadCount
        )
    }
}

enum ForumHubRoutePolicy {
    static func route(forInput input: String) -> ForumHubRoute? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return nil }
        return ForumHubRoute(
            forum: Forum(
                id: 0,
                name: trimmed,
                displayName: "\(trimmed)吧",
                avatarURL: nil,
                memberCount: 0,
                threadCount: 0
            )
        )
    }

    static func route(for forum: Forum) -> ForumHubRoute {
        ForumHubRoute(forum: forum)
    }
}

enum ForumHubRowTapTarget: CaseIterable {
    case avatar
    case title
    case subtitle
    case rowBackground
    case accessory
}

enum ForumHubTapDestination: Equatable {
    case forum
}

enum ForumHubTapPolicy {
    static func destination(for _: ForumHubRowTapTarget) -> ForumHubTapDestination {
        .forum
    }
}

struct ForumTile: Identifiable, Equatable {
    let id: String
    let title: String
    let avatarURL: URL?
    let forum: Forum
}

private struct ForumHubCard<Content: View, Header: View>: View {
    @ViewBuilder let content: () -> Content
    @ViewBuilder let header: () -> Header

    var body: some View {
        ReaderCard {
            VStack(alignment: .leading, spacing: TiebaPureTheme.Spacing.xs) {
                header()
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                content()
            }
        }
    }
}

private struct ForumHubSectionHeader<Actions: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let title: LocalizedStringKey
    let symbol: String
    let count: Int
    @ViewBuilder let actions: () -> Actions

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: TiebaPureTheme.Spacing.xs))
        layout {
            HStack(spacing: TiebaPureTheme.Spacing.xs) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .background(
                        TiebaPureTheme.ColorToken.readerTertiarySurface,
                        in: RoundedRectangle(cornerRadius: TiebaPureTheme.Radius.media)
                    )
                    .accessibilityHidden(true)
                Text(title)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityValue(count > 0 ? "\(count) 个贴吧" : "")
                if count > 0 {
                    Text(count, format: .number)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            actions()
        }
    }
}

private struct ForumTileGrid: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let tiles: [ForumTile]
    let onOpen: (Forum) -> Void
    let onDelete: ((String) -> Void)?

    private var columns: [GridItem] {
        let singleColumn = dynamicTypeSize.isAccessibilitySize || onDelete != nil || tiles.count < 2
        return Array(repeating: GridItem(.flexible(), spacing: TiebaPureTheme.Spacing.xs), count: singleColumn ? 1 : 2)
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: TiebaPureTheme.Spacing.xs) {
            ForEach(tiles) { tile in
                ForumTileButton(
                    tile: tile,
                    wrapsName: dynamicTypeSize.isAccessibilitySize || onDelete != nil,
                    onOpen: { onOpen(tile.forum) },
                    onDelete: onDelete.map { delete in { delete(tile.id) } }
                )
            }
        }
    }
}

private struct ForumTileButton: View {
    let tile: ForumTile
    let wrapsName: Bool
    let onOpen: () -> Void
    let onDelete: (() -> Void)?

    var body: some View {
        if let onDelete {
            tileSurface {
                HStack(spacing: TiebaPureTheme.Spacing.xs) {
                    identity
                    Button(role: .destructive, action: onDelete) {
                        Image(systemName: "minus.circle")
                            .foregroundStyle(.red)
                            .minTouchTarget()
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("删除\(tile.title)")
                    .accessibilityIdentifier("forum-hub-recent-delete")
                }
            }
        } else {
            Button(action: onOpen) {
                tileSurface { identity }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("进入\(tile.title)")
            .accessibilityIdentifier("forum-hub-forum-row")
        }
    }

    private var identity: some View {
        HStack(spacing: TiebaPureTheme.Spacing.xs) {
            AvatarView(url: tile.avatarURL, title: tile.title, size: TiebaPureTheme.AvatarSize.small, style: .forum)
                .accessibilityHidden(true)
            Text(tile.title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(wrapsName ? nil : 2)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func tileSurface<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: TiebaPureTheme.Radius.media)
        return content()
            .padding(.horizontal, TiebaPureTheme.Spacing.xs)
            .padding(.vertical, TiebaPureTheme.Spacing.xxs)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .background(TiebaPureTheme.ColorToken.readerTertiarySurface, in: shape)
            .contentShape(shape)
    }
}
