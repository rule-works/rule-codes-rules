#if Command
    extension Conversion {
        internal enum Collected {}
    }

    extension Conversion.Collected {
        internal static let protocols: Swift::Set<Swift::String> = [
            "Collection", "BidirectionalCollection", "RandomAccessCollection", "MutableCollection", "RangeReplaceableCollection", "StringProtocol",
        ]

        private static let plain: Swift::Set<Swift::String> = [
            "Swift.String", "String", "Substring", "UnsafeRawBufferPointer", "UnsafeMutableRawBufferPointer",
        ]

        private static let generic = [
            "[", "ArraySlice<", "ContiguousArray<", "Set<", "Dictionary<", "UnsafeBufferPointer<", "UnsafeMutableBufferPointer<",
        ]

        internal static func isCollection(_ type: Swift::String) -> Swift::Bool {
            plain.contains(type) || (generic.contains(where: type.hasPrefix) && closes(type))
        }

        private static func closes(_ type: Swift::String) -> Swift::Bool {
            var depth = 0
            for character in type.dropLast() {
                if "[<(".contains(character) { depth += 1 }
                guard "]>)".contains(character) else { continue }
                depth -= 1
                if depth == 0 { return false }
            }
            return depth == 1 && type.last.map("]>)".contains) == true
        }
    }
#endif
