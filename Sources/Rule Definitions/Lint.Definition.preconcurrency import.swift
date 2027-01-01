#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `preconcurrency import`: Self {
            Self(
                Rule(
                    "preconcurrency import",
                    statement: "a product imports every module as it is, never with `@preconcurrency`.",
                    reason: nil,
                    basis: .judgement(nil),
                    fix: nil,
                    check: .detector(
                        sees: "a top-level import with `@preconcurrency`",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach(
                        "in a product",
                        at: "Sources/Census Camera/Camera.swift",
                        "@preconcurrency import AVFoundation\nimport Census"
                    ),
                    .passes(
                        "plain imports",
                        at: "Sources/Census Camera/Camera.swift",
                        "import AVFoundation\nimport Census"
                    ),
                ]
            )
        }
    }
#endif
