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
// Exercise the cover and both inner-display orientations in one scene, even without
// programmatic hinge control. Only used with the offline UI test fixtures.
private struct ReaderResizeUITestHost: View {
    @State private var expanded = false
    @State private var landscape = false

    private var targetSize: CGSize {
        if !expanded { return CGSize(width: 466, height: 678) }
        return landscape ? CGSize(width: 951, height: 669) : CGSize(width: 669, height: 951)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(expanded ? "收起" : "展开") { expanded.toggle() }
                    .minTouchTarget()
                    .accessibilityIdentifier("reader-resize")
                Button("旋转") { landscape.toggle() }
                    .minTouchTarget()
                    .disabled(!expanded)
                    .accessibilityIdentifier("reader-rotate")
            }
            GeometryReader { proxy in
                let scale = min(1, proxy.size.width / targetSize.width, proxy.size.height / targetSize.height)
                HomeView(account: nil)
                    .environment(\.horizontalSizeClass, expanded ? .regular : .compact)
                    .readerViewport(onPhone: true)
                    .frame(width: targetSize.width * scale, height: targetSize.height * scale)
                    .clipped()
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("reader-test-viewport")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
    }
}
#endif
