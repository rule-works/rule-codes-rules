#if Command
    extension Swift.String {
        var identifier: Swift.String {
            let plain = first.map { $0.isLetter || $0 == "_" } == true && allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" }
            return plain && self != "Self" && self != "Any" ? self : "`\(self)`"
        }

        func with(_ new: Swift.String, for old: Swift.String) -> Swift.String {
            split(separator: old, omittingEmptySubsequences: false).joined(separator: new)
        }
    }
#endif
