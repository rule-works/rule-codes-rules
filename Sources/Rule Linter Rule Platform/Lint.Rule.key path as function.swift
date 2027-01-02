#if Command
    public import Lint
    public import Lint_Place
    public import Fleet
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Byte
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `key path as function` = Lint.Rule.`key path as function`(in: .init())

        public static func `key path as function`(in standing: Fleet::Fleet.Repository.Standing) -> Lint.Rule {
            let definition: Lint.Definition =
                switch standing.embedded {
                case .every: .`key path as function`(built: "Owner")
                case .target(let name): .`key path as function`(built: name)
                case nil: .`key path as function`
                }
            return Lint.Rule(
                definition,
                repair: { source in
                    let embedded = standing.embedded ?? `Platform Embedded Build`.inferred(source.place)
                    let found = `Platform Key Path Function`.found(in: source.tree)
                    guard !found.isEmpty, `Platform Embedded Build`.compiles(source, embedded: embedded) else { return .unchanged }
                    guard let contents = `Platform Key Path Function`.repaired(source.tree, found: found) else {
                        return .refused(.other(code: "key-path-capture", detail: "a subscript of the key path names `$`"))
                    }
                    return .edits([.rewrite(path: source.path, contents: contents)])
                },
                sites: { source in
                    let embedded = standing.embedded ?? `Platform Embedded Build`.inferred(source.place)
                    guard `Platform Embedded Build`.compiles(source, embedded: embedded) else { return nil }
                    let found = `Platform Key Path Function`.found(in: source.tree)
                    let converted = found.isEmpty ? [] : Lint.Rule.converted(in: source)
                    return found.filter { !converted.contains($0.node.positionAfterSkippingLeadingTrivia.utf8Offset) }.map { found in
                        Lint.Rule.Site(
                            found.node,
                            case: "key path as function",
                            ["path": found.node.trimmedDescription, "closure": found.closure ?? "{ … }"]
                        )
                    }
                }
            )
        }
    }
#endif
