import Accessibility
import SwiftUI

struct RootView: View {
    @Bindable var store: Store
    @Environment(\.scenePhase) private var phase

    var body: some View {
        content
            .overlay(alignment: .top) {
                if store.sheet == nil, store.thread?.sheet == nil {
                    NoticeStack(store: store)
                }
            }
            .sheet(item: $store.sheet) { sheet in
                SheetContent(store: store, sheet: sheet)
                    .overlay(alignment: .top) { NoticeStack(store: store) }
            }
            .onOpenURL { url in store.openLink(url) }
            .onChange(of: phase) { _, phase in store.enter(phase) }
            .sensoryFeedback(.success, trigger: store.pairedCount)
    }

    @ViewBuilder private var content: some View {
        if store.hosts == nil {
            Color(uiColor: .systemBackground)
                .ignoresSafeArea()
        } else if store.needsPairing {
            NavigationStack {
                PairView(store: store)
            }
        } else {
            ThreadsView(store: store)
        }
    }
}

private struct SheetContent: View {
    let store: Store
    let sheet: Sheet

    var body: some View {
        switch sheet {
        case .newThread:
            NewThreadView(store: store, new: store.newThread)
        case .settings:
            SettingsView(store: store)
        case .pair:
            NavigationStack {
                PairView(store: store)
                    .toolbar { CloseButton() }
            }
        }
    }
}

private struct ThreadsView: View {
    let store: Store
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        NavigationSplitView(preferredCompactColumn: column) {
            InboxView(store: store, isCompact: width == .compact)
        } detail: {
            detail
        }
    }

    @ViewBuilder private var detail: some View {
        if let thread = store.thread, store.open != nil || width == .compact {
            ThreadView(store: store, thread: thread)
                .id(ObjectIdentifier(thread))
        } else {
            ContentUnavailableView("No Thread Selected", systemImage: "bubble.left")
        }
    }

    private var column: Binding<NavigationSplitViewColumn> {
        Binding(
            get: { store.open == nil ? .sidebar : .detail },
            set: { column in
                if column == .sidebar { store.show(nil) }
            }
        )
    }
}

struct NoticeStack: View {
    let store: Store

    var body: some View {
        VStack(spacing: Design.Space.small) {
            ForEach(store.notices.suffix(3)) { notice in
                NoticeCard(notice: notice) { store.dismiss(notice) }
            }
        }
        .padding(.horizontal, Design.Space.medium)
        .readingColumn()
    }
}

private struct NoticeCard: View {
    let notice: Notice
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Design.Space.small) {
            MessageLine(text: notice.text, symbol: notice.level.symbol, color: notice.level.color)
                .frame(maxWidth: .infinity, minHeight: Design.Size.touch, alignment: .leading)
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .touchTarget()
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss")
        }
        .padding(.leading, Design.Space.medium)
        .background(.regularMaterial, in: .rect(cornerRadius: Design.Size.cardRadius))
        .task {
            AccessibilityNotification.Announcement(notice.text).post()
            guard notice.level == .info else { return }
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled { dismiss() }
        }
    }
}
