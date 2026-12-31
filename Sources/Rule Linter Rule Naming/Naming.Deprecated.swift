#if Command
    internal import SwiftSyntax

    extension Naming {
        internal enum Deprecated {}
    }

    extension Naming.Deprecated {
        internal static func spans(
            in tree: SourceFileSyntax,
            converter: SourceLocationConverter
        ) -> [(start: SourceLocation, end: SourceLocation)] {
            Finder.spans(in: tree).map { span in
                (converter.location(for: span.start), converter.location(for: span.end))
            }
        }

        internal static func marks(_ attributes: AttributeListSyntax) -> Swift::Bool {
            attributes.contains { element in
                guard let attribute = element.as(AttributeSyntax.self),
                    attribute.attributeName.trimmedDescription == "available",
                    case .availability(let arguments)? = attribute.arguments
                else { return false }
                let tokens = arguments.map { $0.argument.trimmedDescription }
                return tokens.first == "*" && tokens.dropFirst().contains("deprecated")
            }
        }
    }
#endif
