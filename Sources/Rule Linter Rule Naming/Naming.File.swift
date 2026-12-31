#if Command
    internal import Path

    extension Naming {
        internal struct File {
            let isTest: Swift::Bool
            let directories: [Swift::String]
            let name: Swift::String
            let stem: Swift::String

            init?(_ path: Path::Path) {
                var parts = path.portable.split(separator: "/").map(Swift::String.init)
                guard let file = parts.popLast(), file.hasSuffix(".swift") else { return nil }
                let inside = parts.drop { $0 != "Sources" && $0 != "Tests" }
                guard let root = inside.first else { return nil }
                isTest = root == "Tests"
                directories = Swift::Array(inside.dropFirst())
                name = Swift::String(file.dropLast(".swift".count))
                let plain = name.prefix { $0 != "+" }
                stem = plain.split(separator: " where ", maxSplits: 1, omittingEmptySubsequences: false).prefix(1).joined()
            }
        }
    }

    extension Naming.File {
        var suffix: Swift::Substring { name.dropFirst(stem.count) }
    }
#endif
