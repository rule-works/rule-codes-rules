#if Command
    extension Conversion {
        internal enum Kind: Sendable {
            case string
            case characters
            case bytes
            case octets
            case growable
            case list
            case integer
            case integers
            case unsigned
            case literal(Swift::String)
        }
    }
#endif
