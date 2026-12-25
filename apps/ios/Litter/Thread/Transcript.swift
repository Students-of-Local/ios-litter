import SwiftUI

struct Transcript: UIViewRepresentable {
    let thread: ThreadModel
    let rows: [RowID]
    let goal: Goal?

    func makeCoordinator() -> TranscriptController {
        TranscriptController(thread: thread)
    }

    func makeUIView(context: Context) -> TranscriptList {
        context.coordinator.list
    }

    func updateUIView(_ list: TranscriptList, context: Context) {
        context.coordinator.show(rows)
        context.coordinator.reach(goal)
    }
}

@MainActor
final class TranscriptController: NSObject, UICollectionViewDelegate {
    let list: TranscriptList
    private let thread: ThreadModel
    private let source: UICollectionViewDiffableDataSource<Int, RowID>
    private var shown: [RowID] = []
    private var reached: Goal?

    private static let rowsFromTop = 6

    init(thread: ThreadModel) {
        let list = TranscriptList()
        let registration = UICollectionView.CellRegistration<UICollectionViewCell, RowID> { cell, _, row in
            if case .item(let id) = row {
                thread.item(id)?.appear()
            }
            cell.contentConfiguration = UIHostingConfiguration {
                TranscriptRow(thread: thread, row: row)
            }
            .margins(.all, 0)
        }
        self.list = list
        self.thread = thread
        source = UICollectionViewDiffableDataSource<Int, RowID>(collectionView: list) { list, index, row in
            list.dequeueConfiguredReusableCell(using: registration, for: index, item: row)
        }
        super.init()
        list.delegate = self
        list.atEndChanged = { atEnd in
            Task { thread.atEnd = atEnd }
        }
        thread.follow = { [weak list] on in list?.follow(on) }
    }

    func show(_ rows: [RowID]) {
        guard rows != shown else { return }
        let anchor = list.reading.follows ? nil : list.anchor(skippingFirst: shown.first == .older)
        let anchored = anchor.flatMap { source.itemIdentifier(for: $0.index) }
        shown = rows
        var snapshot = NSDiffableDataSourceSnapshot<Int, RowID>()
        snapshot.appendSections([0])
        snapshot.appendItems(rows, toSection: 0)
        source.apply(snapshot, animatingDifferences: false)
        if let anchor, let anchored, let index = source.indexPath(for: anchored) {
            list.restore(TranscriptList.Anchor(index: index, distance: anchor.distance))
        } else if list.reading.follows, !list.bounds.isEmpty {
            list.layOutAtEnd()
        }
    }

    func reach(_ goal: Goal?) {
        guard let goal, goal != reached, !list.bounds.isEmpty, let index = source.indexPath(for: goal.row) else { return }
        reached = goal
        list.follow(false)
        list.bringToTop(index)
    }

    func collectionView(
        _ collectionView: UICollectionView,
        willDisplay cell: UICollectionViewCell,
        forItemAt indexPath: IndexPath
    ) {
        if !list.reading.follows, indexPath.item < Self.rowsFromTop {
            thread.loadOlder()
        }
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        list.follow(false)
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        list.take(.scrolled(list.extent))
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate {
            list.take(.rested)
        }
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        list.take(.rested)
    }

    func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        list.take(.rested)
    }

    func scrollViewShouldScrollToTop(_ scrollView: UIScrollView) -> Bool {
        list.follow(false)
        return true
    }
}
