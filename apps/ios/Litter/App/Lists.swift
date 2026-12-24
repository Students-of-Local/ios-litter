extension Array {
    func grouped(_ belongs: (Element, Element) -> Bool) -> [ArraySlice<Element>] {
        let starts = indices.filter { $0 == 0 || !belongs(self[$0 - 1], self[$0]) }
        return zip(starts, starts.dropFirst() + [count]).map { self[$0..<$1] }
    }

    func uniqued<Key: Hashable>(by key: (Element) -> Key) -> [Element] {
        var seen: Set<Key> = []
        return filter { seen.insert(key($0)).inserted }
    }
}
