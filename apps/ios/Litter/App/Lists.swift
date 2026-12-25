extension RandomAccessCollection where Index == Int {
    func grouped(_ belongs: (Element, Element) -> Bool) -> [SubSequence] {
        let starts = indices.filter { $0 == startIndex || !belongs(self[$0 - 1], self[$0]) }
        return zip(starts, starts.dropFirst() + [endIndex]).map { self[$0..<$1] }
    }
}

extension Array {
    func uniqued<Key: Hashable>(by key: (Element) -> Key) -> [Element] {
        var seen: Set<Key> = []
        return filter { seen.insert(key($0)).inserted }
    }
}
