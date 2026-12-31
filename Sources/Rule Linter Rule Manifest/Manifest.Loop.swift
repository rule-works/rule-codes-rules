#if Command
    extension Manifest {
        internal struct Loop {
            let head: Swift::Substring
            let body: Swift::Substring
            let rest: Swift::Substring
        }
    }

    extension Manifest.Loop {
        internal init?(_ text: Swift::Substring) {
            self.head = text.prefix { $0 != "{" }
            let opened = text.dropFirst(head.count).dropFirst()
            var inner = 0
            self.body = opened.prefix { character in
                switch character {
                case "{":
                    inner &+= 1

                case "}":
                    guard inner > 0 else { return false }
                    inner -= 1

                default:
                    break
                }
                return true
            }
            let closed = opened.dropFirst(body.count)
            guard !closed.isEmpty else { return nil }
            self.rest = closed.dropFirst()
        }

        internal var text: Swift::String { "\(head){\(body)}" }
    }
#endif
