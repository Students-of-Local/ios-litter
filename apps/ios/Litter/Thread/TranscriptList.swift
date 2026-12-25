import UIKit

final class TranscriptList: UICollectionView {
    struct Anchor {
        let index: IndexPath
        let distance: CGFloat
    }

    private(set) var reading = Reading() {
        didSet {
            if reading.atEnd != oldValue.atEnd {
                atEndChanged(reading.atEnd)
            }
        }
    }
    var atEndChanged: (Bool) -> Void = { _ in }

    private static let endSlack: CGFloat = 32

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

    func take(_ event: Reading.Event) {
        reading = reading.after(event, isNearEnd: endOffset - contentOffset.y < Self.endSlack)
    }

    func follow(_ on: Bool) {
        take(.asked(toFollow: on))
        if on {
            pin()
        }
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

    func layOutAtEnd() {
        for _ in 0..<4 {
            let before = contentOffset.y
            layoutIfNeeded()
            guard abs(contentOffset.y - before) > 0.5 else { return }
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard extent != reading.extent else { return }
        take(.laidOut(extent, isMoving: isTracking || isDecelerating))
        if reading.follows {
            pin()
        }
    }

    var extent: Reading.Extent {
        Reading.Extent(
            content: contentSize.height,
            visible: bounds.height - adjustedContentInset.top - adjustedContentInset.bottom
        )
    }

    private var startOffset: CGFloat { -adjustedContentInset.top }

    private var endOffset: CGFloat {
        max(startOffset, contentSize.height - bounds.height + adjustedContentInset.bottom)
    }

    private func pin() {
        if abs(contentOffset.y - endOffset) > 0.5 {
            setContentOffset(CGPoint(x: contentOffset.x, y: endOffset), animated: false)
        }
    }
}
