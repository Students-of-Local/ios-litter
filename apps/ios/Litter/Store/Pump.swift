import QuartzCore

final class Bell: Waker {
    let rings: AsyncStream<Void>
    private let ring: AsyncStream<Void>.Continuation

    init() {
        let (rings, ring) = AsyncStream.makeStream(of: Void.self, bufferingPolicy: .bufferingNewest(1))
        self.rings = rings
        self.ring = ring
    }

    func wake() {
        ring.yield()
    }
}

@MainActor
final class FramePump: NSObject {
    private let fire: () -> Void
    private var link: CADisplayLink?

    init(fire: @escaping () -> Void) {
        self.fire = fire
        super.init()
        let link = CADisplayLink(target: self, selector: #selector(frame))
        link.isPaused = true
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func request() {
        link?.isPaused = false
    }

    @objc private func frame() {
        link?.isPaused = true
        fire()
    }
}
