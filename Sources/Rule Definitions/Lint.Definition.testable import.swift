#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `testable import`: Self {
            Self(
                Rule(
                    "testable import",
                    statement: "A test calls what a user can call; internal code that no public call reaches is dead.",
                    reason: "Import the module plainly.",
                    basis: .judgement(nil),
                    fix: nil,
                    cases: [
                        .init(
                            "import",
                            "`@‹attribute› import ‹module›` reaches past the public interface. A test calls what a user can call; internal "
                                + "code that no public call reaches is dead. Import the module plainly."
                        )
                    ],
                    check: .detector(sees: "an import with `@testable` or `@_spi` in a test file", repair: .cheap)
                ),
                applies: .always,
                examples: [
                    .breach(
                        "of a module",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        count: 2,
                        "@testable import Fixture\n@_spi(Internals) import Other"
                    ),
                    .passes(
                        "public interface only",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        "import Fixture\nimport Testing"
                    ),
                ]
            )
        }
    }
#endif
