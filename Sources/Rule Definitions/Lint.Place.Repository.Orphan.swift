#if Command
    public import Lint_Place
    internal import Fleet_Policy

    extension Lint.Place.Repository {
        public struct Orphan: Hashable, Sendable {
            public let number: Swift::String
            public let family: Swift::String
        }

        public var orphan: Orphan? {
            guard let namespaces else { return nil }
            let held = Swift::Set(namespaces.map { $0.lowercased() })
            var family: [Swift::String] = []
            for word in words {
                if word.first?.isNumber == true, family.last?.first?.isNumber == true, !held.contains(family.joined(separator: "-")) {
                    return Orphan(number: word, family: family.joined(separator: "-"))
                }
                family.append(word)
            }
            return nil
        }
    }
#endif
