#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `unimplemented by hand`: Self {
            Self(
                Rule(
                    "unimplemented by hand",
                    statement: "an `@Interface` value whose operations only report that they are unimplemented is written "
                        + "`X(answering: .unimplemented)`, not closure by closure.",
                    reason: "A closure per operation repeats the contract and decides nothing.",
                    basis: .judgement("rule-codes/Issues#244"),
                    fix: nil,
                    check: .detector(
                        sees: "a type built from a closure that calls `Interface.Unimplemented.value` and then at most returns "
                            + "or throws; a closure that does anything else is passed over",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach(
                        "closure per operation",
                        at: "Sources/Census Dependency/Census.Directory+Dependency.Key.swift",
                        "extension Census.Directory: Dependency.Key.Test {\n"
                            + "    public static let testValue = Census.Directory(\n"
                            + "        home: { _ throws(Census.Absence) in\n"
                            + "            Interface.Unimplemented.value(output: Void.self, failure: Never.self, operation: \"home\")\n"
                            + "            throw .unreadable\n        }\n    )\n}"
                    ),
                    .passes(
                        "one line",
                        at: "Sources/Census Dependency/Census.Directory+Dependency.Key.swift",
                        "extension Census.Directory: Dependency.Key.Test {\n"
                            + "    public static let testValue = Census.Directory(answering: .unimplemented)\n}"
                    ),
                    .passes(
                        "a closure that answers",
                        at: "Tests/Census Tests/Home Tests.swift",
                        "let directory = Census.Directory(home: { _ in .sample })"
                    ),
                ]
            )
        }
    }
#endif
