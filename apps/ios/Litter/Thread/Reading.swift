import CoreGraphics

struct Reading: Equatable {
    struct Extent: Equatable {
        var content: CGFloat = 0
        var visible: CGFloat = 0
    }

    enum Event {
        case asked(toFollow: Bool)
        case scrolled(Extent)
        case rested
        case laidOut(Extent, isMoving: Bool)
    }

    let follows: Bool
    let atEnd: Bool
    let extent: Extent

    init(follows: Bool = true, isNearEnd: Bool = true, extent: Extent = Extent()) {
        self.follows = follows
        self.atEnd = follows || isNearEnd
        self.extent = extent
    }

    func after(_ event: Event, isNearEnd: Bool) -> Reading {
        switch event {
        case .asked(let toFollow):
            Reading(follows: toFollow, isNearEnd: isNearEnd, extent: extent)
        case .scrolled(let now):
            Reading(follows: follows && (isNearEnd || now != extent), isNearEnd: isNearEnd, extent: extent)
        case .rested:
            Reading(follows: follows || isNearEnd, isNearEnd: isNearEnd, extent: extent)
        case .laidOut(let now, let isMoving):
            Reading(
                follows: follows || (isNearEnd && !isMoving && now.content < extent.content),
                isNearEnd: isNearEnd,
                extent: now
            )
        }
    }
}
