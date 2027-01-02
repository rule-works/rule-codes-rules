#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `conversion by hand` = Lint.Rule.`conversion by hand`(beneath: [])

        public static func `conversion by hand`(beneath: Swift::Set<Swift::String>) -> Lint.Rule {
            Lint.Rule(
                .`conversion by hand`,
                repair: { source in
                    guard let contents = Conversion.repaired(source, beneath: beneath) else { return .unchanged }
                    return .edits([.rewrite(path: source.path, contents: contents)])
                },
                sites: { source in
                    Conversion.found(in: source, beneath: beneath).map { found in
                        Lint.Rule.Site(
                            found.node,
                            case: "conversion by hand",
                            [
                                "form": Conversion.oneLine(found.node.trimmedDescription),
                                "call": Conversion.oneLine(found.call),
                                "function": found.conversion.function,
                                "package": found.conversion.package,
                            ]
                        )
                    }
                }
            )
        }

        public static func converted(in source: borrowing Lint.Source.Parsed) -> Swift::Set<Swift::Int> {
            Conversion.converted(by: Conversion.found(in: source))
        }
    }
#endif
