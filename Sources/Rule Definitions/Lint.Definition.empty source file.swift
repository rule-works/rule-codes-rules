#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `empty source file`: Self {
            Self(
                Rule(
                    "empty source file",
                    statement: "a Swift file holds code.",
                    reason: "A file with nothing but white space is deleted (`rule codes lint --fix` does, unless it is the only source of its "
                        + "target or the manifest names it).",
                    basis: .judgement(nil),
                    fix: nil,
                    check: .detector(
                        sees: "a Swift file under `Sources/` or `Tests/` that holds nothing but white space",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach(
                        "nothing",
                        at: "Sources/Structure Core/exports.swift",
                        ""
                    ),
                    .breach(
                        "blank lines",
                        at: "Tests/Structure Core Tests/Value Tests.swift",
                        "\n\n  \n"
                    ),
                    .passes(
                        "import",
                        at: "Sources/Structure Core/exports.swift",
                        "public import Lint\n"
                    ),
                    .passes(
                        "empty extension",
                        at: "Sources/Structure Core/Value.swift",
                        "extension Value {}\n"
                    ),
                ]
            )
        }
    }
#endif
