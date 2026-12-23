import Foundation
import SwiftUI

@main
struct TiebaPureApp: App {
    @StateObject private var environment = AppEnvironment.live()
    @StateObject private var appearanceStore = AppAppearanceStore.live()
    @StateObject private var readingPreferencesStore = ReadingPreferencesStore.live()
    @StateObject private var readerFontStore = ReaderFontStore.shared

    var body: some Scene {
        WindowGroup {
            Group {
#if DEBUG
                if ProcessInfo.processInfo.arguments.contains("UITEST_REMOTE_IMAGE_REUSE") {
                    RemoteImageReuseUITestHost()
                } else if ProcessInfo.processInfo.arguments.contains("UITEST_READER_MEDIA_POLICY") {
                    ReaderMediaPolicyUITestHost()
                } else if ProcessInfo.processInfo.arguments.contains("UITEST_IMAGE_VIEWER") {
                    ImageViewerUITestHost()
                } else if ProcessInfo.processInfo.arguments.contains("UITEST_READER_RESIZE") {
                    ReaderResizeUITestHost()
                } else {
                    RootView()
                }
#else
                RootView()
#endif
            }
            .environmentObject(environment)
            .environmentObject(environment.contentSubmissionSettingsStore)
            .environmentObject(environment.forumSignSettingsStore)
            .environmentObject(environment.forumSignCoordinator)
            .environmentObject(appearanceStore)
            .environmentObject(readingPreferencesStore)
            .environmentObject(readerFontStore)
            .environment(\.readingPreferences, readingPreferencesStore.preferences)
            .preferredColorScheme(appearanceStore.selection.preferredColorScheme)
            .task(id: readerFontStore.isReady) {
                guard readerFontStore.isReady else { return }
                readingPreferencesStore.reconcileAvailableImportedFonts(readerFontStore.entries)
            }
        }
    }
}

#if DEBUG
// Exercise both display sizes in one scene, even on runtimes without
// programmatic hinge control. Only used with the offline UI test fixtures.
private struct ReaderResizeUITestHost: View {
    @State private var expanded = false

    var body: some View {
        VStack(spacing: 0) {
            Button(expanded ? "收起" : "展开") { expanded.toggle() }
                .minTouchTarget()
                .accessibilityIdentifier("reader-resize")
            HomeView(account: nil)
                .environment(\.horizontalSizeClass, expanded ? .regular : .compact)
                .frame(width: expanded ? 669 : 466, height: expanded ? 951 : 678)
                .clipped()
        }
    }
}
#endif
