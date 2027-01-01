#if Command
    internal import Path

    extension Naming {
        internal struct Words {
            internal let known: Swift::Set<Swift::String>
            internal let title: Swift::String?
            internal var publication: [Swift::String] = []
            internal var local: Swift::String? = nil
        }
    }

    extension Naming.Words {
        internal func contains(_ name: Swift::String) -> Swift::Bool {
            guard !known.contains(name) else { return true }
            let folded = name.lowercased()
            return folded == title || folded == local || (!publication.isEmpty && folded == publication.joined())
        }

        internal func located(at path: Path::Path) -> Self {
            var located = self
            located.local = title(ofTargetAt: path)
            return located
        }

        internal func title(ofTargetAt path: Path::Path) -> Swift::String? {
            let own = words(ofTargetAt: path)
            let title = (own.last == "types" ? own.dropLast() : own[...]).joined()
            return title.isEmpty ? nil : title
        }

        internal func titles(spelledByTargetAt path: Path::Path) -> [Swift::String] {
            let own = words(ofTargetAt: path)
            return own.indices.flatMap { first in (first..<own.count).map { own[first...$0].joined() } }
        }

        private func words(ofTargetAt path: Path::Path) -> [Swift::String] {
            let folders = path.portable.split(separator: "/")
            guard !publication.isEmpty, let sources = folders.lastIndex(of: "Sources"),
                let target = folders.dropFirst(sources + 1).dropLast().first
            else { return [] }
            let words = target.split(separator: " ").map { $0.lowercased() }
            guard words.starts(with: publication) else { return [] }
            return Swift::Array(words.dropFirst(publication.count))
        }
    }

    extension Naming.Words: Swift::ExpressibleByArrayLiteral {
        internal init(arrayLiteral elements: Swift::String...) {
            self.init(known: Swift::Set(elements), title: nil)
        }
    }
#endif
