import SwiftUI

struct ThreadsView: View {
    let store: Store
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        if UIDevice.current.userInterfaceIdiom == .pad, width == .regular {
            Columns(store: store, thread: store.thread)
                .ignoresSafeArea()
        } else {
            Pages(store: store, thread: store.thread)
                .ignoresSafeArea()
        }
    }
}

private typealias ThreadPage = UIHostingController<ThreadView>

@MainActor
private func inboxStack(_ store: Store, search: SearchFieldPlacement) -> UINavigationController {
    let inbox = InboxView(store: store, searchPlacement: search)
    let stack = UINavigationController(rootViewController: UIHostingController(rootView: inbox))
    stack.navigationBar.prefersLargeTitles = true
    return stack
}

@MainActor
private func page(_ store: Store, _ thread: ThreadModel) -> UIViewController {
    ThreadPage(rootView: ThreadView(store: store, thread: thread))
}

@MainActor
private func shown(on page: UIViewController?) -> ThreadModel? {
    (page as? ThreadPage)?.rootView.thread
}

private struct Pages: UIViewControllerRepresentable {
    let store: Store
    let thread: ThreadModel?

    func makeCoordinator() -> BackWatcher {
        BackWatcher(store: store)
    }

    func makeUIViewController(context: Context) -> UINavigationController {
        let stack = inboxStack(store, search: .automatic)
        stack.delegate = context.coordinator
        return stack
    }

    func updateUIViewController(_ stack: UINavigationController, context: Context) {
        guard shown(on: stack.viewControllers.last) !== thread else { return }
        let inbox = stack.viewControllers.prefix(1)
        stack.setViewControllers(inbox + (thread.map { [page(store, $0)] } ?? []), animated: stack.view.window != nil)
    }
}

@MainActor
private final class BackWatcher: NSObject, UINavigationControllerDelegate {
    private let store: Store

    init(store: Store) {
        self.store = store
    }

    func navigationController(_ stack: UINavigationController, didShow page: UIViewController, animated: Bool) {
        let left = shown(on: stack.transitionCoordinator?.viewController(forKey: .from))
        if left != nil, left === store.thread, shown(on: page) == nil {
            store.show(nil)
        }
    }
}

private struct Columns: UIViewControllerRepresentable {
    let store: Store
    let thread: ThreadModel?

    func makeUIViewController(context: Context) -> UISplitViewController {
        let columns = UISplitViewController(style: .doubleColumn)
        columns.setViewController(inboxStack(store, search: .navigationBarDrawer(displayMode: .always)), for: .primary)
        columns.setViewController(UINavigationController(), for: .secondary)
        return columns
    }

    func updateUIViewController(_ columns: UISplitViewController, context: Context) {
        guard let stack = columns.viewController(for: .secondary) as? UINavigationController else { return }
        if let last = stack.viewControllers.last, shown(on: last) === thread { return }
        stack.setViewControllers([thread.map { page(store, $0) } ?? UIHostingController(rootView: NoThread())], animated: false)
    }
}

private struct NoThread: View {
    var body: some View {
        ContentUnavailableView("No Thread Selected", systemImage: "bubble.left")
    }
}
