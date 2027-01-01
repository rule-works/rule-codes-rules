#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `windows path name`: Self {
            Self(
                Rule(
                    "windows path name",
                    statement: "every file under Sources or Tests has a name that Git can check out on Windows.",
                    reason: nil,
                    basis: .judgement(nil),
                    fix: nil,
                    cases: [Rule.Case("refused", "`‹path›` cannot be checked out by Git on Windows: ‹refusal›; rename it.")],
                    check: .detector(
                        sees: "the names of a file's folders and of the file, from `Sources` or `Tests` on",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .passes(
                        "ordinary",
                        at: "Sources/Structure Core/Value.swift",
                        "struct Value {}"
                    ),
                    .breach(
                        "colon",
                        at: "Sources/Structure Core/Array where Element: Comparable.swift",
                        "extension Array where Element: Comparable {}"
                    ),
                    .breach(
                        "device",
                        at: "Tests/Structure Tests/aux.swift",
                        "struct Value {}"
                    ),
                ]
            )
        }
    }
#endif
