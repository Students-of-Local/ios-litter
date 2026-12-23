import UIKit

final class TranscriptList: UICollectionView {
    struct Anchor {
        let index: IndexPath
        let distance: CGFloat
    }

    private(set) var follows = true
    var atEndChanged: (Bool) -> Void = { _ in }
    private var saidAtEnd = true
    private var measured = Measure()

    private static let endSlack: CGFloat = 32

    private struct Measure: Equatable {
        var content: CGFloat = 0
        var visible: CGFloat = 0
    }

    init() {
        let size = NSCollectionLayoutSize(widthDimension: .fractionalWidth(1), heightDimension: .estimated(96))
        let group = NSCollectionLayoutGroup.vertical(layoutSize: size, subitems: [NSCollectionLayoutItem(layoutSize: size)])
        let layout = UICollectionViewCompositionalLayout(section: NSCollectionLayoutSection(group: group))
        super.init(frame: .zero, collectionViewLayout: layout)
        backgroundColor = .clear
        allowsSelection = false
        alwaysBounceVertical = true
        keyboardDismissMode = .interactive
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    func follow(_ on: Bool) {
        follows = on
        if on {
            pin()
        }
        say(on || isAtEnd)
    }

    func anchor(skippingFirst: Bool) -> Anchor? {
        for index in indexPathsForVisibleItems.sorted() where !(skippingFirst && index.item == 0) {
            if let frame = layoutAttributesForItem(at: index)?.frame {
                return Anchor(index: index, distance: frame.minY - contentOffset.y)
            }
        }
        return nil
    }

    func restore(_ anchor: Anchor) {
        for _ in 0..<4 {
            layoutIfNeeded()
            guard let frame = layoutAttributesForItem(at: anchor.index)?.frame else { return }
            let target = min(max(frame.minY - anchor.distance, startOffset), endOffset)
            guard abs(contentOffset.y - target) > 0.5 else { return }
            contentOffset.y = target
        }
    }

    func bringToTop(_ index: IndexPath) {
        restore(Anchor(index: index, distance: adjustedContentInset.top))
    }

    func settleAfterScroll() {
        if isAtEnd {
            follows = true
        }
        say(isAtEnd)
    }

    func scrolled() {
        if follows, current == measured, !isAtEnd {
            follows = false
        }
        if !follows {
            say(isAtEnd)
        }
    }

    func layOutAtEnd() {
        for _ in 0..<4 {
            let before = contentOffset.y
            layoutIfNeeded()
            guard abs(contentOffset.y - before) > 0.5 else { return }
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let now = current
        guard now != measured else { return }
        let shrank = now.content < measured.content
        measured = now
        if !follows, shrank, !isTracking, !isDecelerating, isAtEnd {
            follows = true
        }
        if follows {
            pin()
        }
        say(follows || isAtEnd)
    }

    private var current: Measure {
        Measure(content: contentSize.height, visible: bounds.height - adjustedContentInset.top - adjustedContentInset.bottom)
    }

    private var startOffset: CGFloat { -adjustedContentInset.top }

    private var endOffset: CGFloat {
        max(startOffset, contentSize.height - bounds.height + adjustedContentInset.bottom)
    }

    private var isAtEnd: Bool { endOffset - contentOffset.y < Self.endSlack }

    private func pin() {
        if abs(contentOffset.y - endOffset) > 0.5 {
            contentOffset.y = endOffset
        }
    }

    private func say(_ atEnd: Bool) {
        guard atEnd != saidAtEnd else { return }
        saidAtEnd = atEnd
        atEndChanged(atEnd)
    }
}
