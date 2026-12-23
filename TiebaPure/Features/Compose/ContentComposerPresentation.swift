import Foundation
import SwiftUI

struct ContentComposerRoute: Identifiable, Equatable {
    let id = UUID()
    var target: ContentSubmissionTarget
}

enum ContentSubmissionRiskPolicy {
    static let acknowledgementKey = "TiebaPure.contentSubmissionRiskAcknowledged.v2"

    static func hasAcknowledged(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: acknowledgementKey)
    }

    static func acknowledge(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: acknowledgementKey)
    }

    static func reset(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: acknowledgementKey)
    }
}

private enum ContentComposerPresentationError: LocalizedError {
    case draftPersistenceUnavailable

    var errorDescription: String? {
        "草稿暂时无法保存，请保留当前页面后重试。"
    }
}

enum ContentComposerDraftLoadState: Equatable {
    case loading
    case loaded
    case unavailable
    case damaged(ContentDraftDamage)
    case deletingDamaged(ContentDraftDamage)
    case damagedDeleteFailed(ContentDraftDamage)

    static func afterDamagedDraftDeletion(
        damage: ContentDraftDamage,
        succeeded: Bool
    ) -> ContentComposerDraftLoadState {
        succeeded ? .loaded : .damagedDeleteFailed(damage)
    }
}

private extension ContentDraftDamage {
    var userFacingMessage: String {
        switch self {
        case .targetMetadata:
            return "本机草稿的发布位置数据无法恢复。为避免发到错误位置，编辑器不会打开这份草稿。"
        case .attachmentContainer:
            return "本机草稿的图片数据无法恢复。为避免覆盖现有内容，编辑器不会打开这份草稿。"
        }
    }

    var accessibilityDescription: String {
        switch self {
        case .targetMetadata:
            return "发布位置数据损坏"
        case .attachmentContainer:
            return "图片数据损坏"
        }
    }
}

struct ContentComposerPresentation: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.dismiss) private var dismiss

    let account: Account
    let target: ContentSubmissionTarget
    let onDismiss: () -> Void
    var onSent: (ContentSubmissionReceipt) -> Void = { _ in }
    var onDraftCleanupFailure: () -> Void = {}

    @State private var draft: ContentDraft?
    @State private var draftLoadState: ContentComposerDraftLoadState = .loading
    @State private var showsRiskConfirmation = false
    @State private var showsDamagedDraftDeletionConfirmation = false
#if DEBUG
    @State private var fixtureDraftLoadAttempts = 0
#endif

    var body: some View {
        Group {
            switch draftLoadState {
            case .loaded:
                ContentComposerView(
                    target: target,
                    initialTitle: draft?.title ?? "",
                    initialBody: draft?.body ?? "",
                    initialImages: draft?.images ?? [],
                    onCancel: close,
                    onSaveDraft: saveDraft,
                    onSend: submit,
                    onSent: finish
                )
            case .loading:
                draftStateNavigation {
                    ReaderStateView.loading("正在恢复草稿")
                        .accessibilityIdentifier("content-composer-loading")
                }
            case .unavailable:
                draftStateNavigation {
                    ReaderStateView.error(
                        title: "无法恢复草稿",
                        message: "本机草稿读取失败。为避免覆盖已有内容，编辑器已暂停打开。",
                        actionTitle: "重试",
                        action: retryDraftLoad
                    )
                    .accessibilityIdentifier("content-composer-draft-load-error")
                }
            case let .damaged(damage):
                damagedDraftNavigation(
                    damage: damage,
                    deletionFailed: false
                )
            case let .deletingDamaged(damage):
                draftStateNavigation {
                    ReaderStateView.loading("正在删除损坏草稿")
                        .accessibilityIdentifier("content-composer-draft-deleting")
                        .accessibilityValue(damage.accessibilityDescription)
                }
            case let .damagedDeleteFailed(damage):
                damagedDraftNavigation(
                    damage: damage,
                    deletionFailed: true
                )
            }
        }
        .task {
            await loadDraft()
        }
        .alert("实验性发布功能", isPresented: $showsRiskConfirmation) {
            Button("取消", role: .cancel) {
                close()
            }
            Button("了解并继续") {
                ContentSubmissionRiskPolicy.acknowledge()
            }
        } message: {
            Text("TiebaPure 通过非官方实验接口发帖和回复。使用时可能触发贴吧风控，导致内容被隐藏或删除、发帖或回帖等账号功能受限；极端情况下账号可能被冻结。若发送结果无法确认，应用不会自动重发，请先刷新页面核对。")
        }
        .confirmationDialog(
            "删除损坏草稿？",
            isPresented: $showsDamagedDraftDeletionConfirmation,
            titleVisibility: .visible
        ) {
            Button("删除草稿并继续", role: .destructive) {
                deleteDamagedDraft()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("损坏草稿无法恢复。删除后将打开空编辑器，此操作无法撤销。")
        }
    }

    private func draftStateNavigation<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        let stateContent = content()
        return NavigationStack {
            ScrollView {
                ReaderCardStack {
                    stateContent.readerCardSurface()
                }
                .frame(maxWidth: .infinity)
            }
            .background(TiebaPureTheme.ColorToken.readerGroupedBackground)
            .navigationTitle("发布内容")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(action: close) {
                        Label("取消", systemImage: "xmark")
                    }
                    .accessibilityIdentifier("content-composer-cancel")
                }
            }
        }
    }

    private func damagedDraftNavigation(
        damage: ContentDraftDamage,
        deletionFailed: Bool
    ) -> some View {
        draftStateNavigation {
            ReaderStateView.error(
                title: deletionFailed ? "删除草稿失败" : "草稿已损坏",
                message: deletionFailed
                    ? "损坏草稿仍保留在本机，编辑器不会覆盖它。请重试删除或稍后再试。"
                    : damage.userFacingMessage,
                actionTitle: deletionFailed ? "重试删除" : "删除草稿并继续",
                action: {
                    showsDamagedDraftDeletionConfirmation = true
                }
            )
            .accessibilityIdentifier(
                deletionFailed
                    ? "content-composer-draft-delete-failed"
                    : "content-composer-draft-damaged"
            )
        }
    }

    @MainActor
    private func loadDraft() async {
#if DEBUG
        if ProcessInfo.processInfo.arguments.contains("UITEST_FAIL_CONTENT_DRAFT_LOAD_ONCE"),
           fixtureDraftLoadAttempts == 0 {
            fixtureDraftLoadAttempts += 1
            draft = nil
            draftLoadState = .unavailable
            return
        }
#endif
        let outcome = await environment.contentDraftStore.loadAsync(
            accountID: account.id,
            target: target
        )
        guard Task.isCancelled == false else { return }
        switch outcome {
        case let .loaded(loadedDraft):
            draft = loadedDraft
            draftLoadState = .loaded
            presentRiskConfirmationIfNeeded()
        case let .damaged(damage):
            draft = nil
            draftLoadState = .damaged(damage)
        case .unavailable:
            draft = nil
            draftLoadState = .unavailable
        }
    }

    private func presentRiskConfirmationIfNeeded() {
        if ContentSubmissionRiskPolicy.hasAcknowledged() == false {
            showsRiskConfirmation = true
        }
    }

    private func retryDraftLoad() {
        draftLoadState = .loading
        Task {
            await loadDraft()
        }
    }

    private func deleteDamagedDraft() {
        let damage: ContentDraftDamage
        switch draftLoadState {
        case let .damaged(currentDamage), let .damagedDeleteFailed(currentDamage):
            damage = currentDamage
        default:
            return
        }

        draftLoadState = .deletingDamaged(damage)
        Task { @MainActor in
            let didDelete = environment.contentDraftStore.delete(
                accountID: account.id,
                target: target
            )
            guard Task.isCancelled == false else { return }
            draft = nil
            draftLoadState = .afterDamagedDraftDeletion(
                damage: damage,
                succeeded: didDelete
            )
            if didDelete {
                presentRiskConfirmationIfNeeded()
            }
        }
    }

    private func saveDraft(_ request: ContentSubmissionRequest) async throws {
        let updatedAt = Date()
        do {
            try await environment.contentDraftStore.saveAsync(
                accountID: account.id,
                target: request.target,
                title: request.title,
                body: request.body,
                images: request.images,
                updatedAt: updatedAt
            )
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw ContentComposerPresentationError.draftPersistenceUnavailable
        }
        draft = ContentDraft(
            accountID: account.id,
            target: request.target,
            title: request.title,
            body: request.body,
            images: request.images,
            updatedAt: updatedAt
        )
    }

    private func submit(_ request: ContentSubmissionRequest) async throws -> ContentSubmissionReceipt {
        try await environment.contentSubmissionCoordinator.submit(
            account: account,
            request: request
        )
    }

    private func finish(_ receipt: ContentSubmissionReceipt) {
        draft = nil
        let didDeleteDraft = environment.contentDraftStore.delete(accountID: account.id, target: target)
        onSent(receipt)
        DispatchQueue.main.async {
            close()
        }
        if didDeleteDraft == false {
            onDraftCleanupFailure()
        }
    }

    private func close() {
        dismiss()
        onDismiss()
    }
}

struct ContentReplyEntryBar: View {
    @Environment(\.readerCardLayout) private var layout
    let title: String
    let accessibilityIdentifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: TiebaPureTheme.Spacing.xs) {
                Image(systemName: "square.and.pencil")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(TiebaPureTheme.ColorToken.primaryAccent)
                    .frame(width: 32, height: 32)
                    .background(TiebaPureTheme.ColorToken.primaryAccent.opacity(0.12), in: Circle())
                    .accessibilityHidden(true)
                Text(title)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, layout.contentInset)
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .contentShape(Rectangle())
            .readerCardSurface()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityHint("打开回复编辑器")
        .accessibilityIdentifier(accessibilityIdentifier)
        .readerDock()
    }
}
