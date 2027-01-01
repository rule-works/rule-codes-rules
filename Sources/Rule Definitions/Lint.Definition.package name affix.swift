#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `package name affix`: Self {
            Self(
                Rule(
                    "package name affix",
                    statement: "a package is named for its concept alone, with no `swift-` prefix and no `-standard` suffix.",
                    reason: nil,
                    basis: .judgement(nil),
                    fix: nil,
                    check: .detector(
                        sees: "the name a manifest gives its package",
                        repair: .cheap
                    )
                ),
                applies: .manifest,
                examples: [
                    .breach(
                        "prefix",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-census\")"
                    ),
                    .breach(
                        "suffix",
                        at: "census-standard/Package.swift",
                        "let package = Package(name: \"census-standard\")"
                    ),
                    .passes(
                        "concept alone",
                        at: "Package.swift",
                        "let package = Package(name: \"census\")"
                    ),
                ]
            )
        }
    }
#endif
