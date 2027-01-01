#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `stored task`: Self {
            Self(
                Rule(
                    "stored task",
                    statement: "a class or actor that stores a `Task` cancels it in its `deinit`, so the work does not outlive its owner.",
                    reason: nil,
                    basis: .judgement("IS6"),
                    fix: nil,
                    check: .detector(
                        sees: "a stored property of a class or actor that holds a `Task` and that no `deinit` cancels; static and "
                            + "computed properties and value types are passed over",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach(
                        "never cancelled",
                        at: "Sources/Census/Sync.swift",
                        count: 2,
                        "final class Sync {\n    var poll: Task<Void, Never>?\n    let watch = Task { await watch() }\n}"
                    ),
                    .passes(
                        "cancelled in deinit",
                        at: "Sources/Census/Sync.swift",
                        "final class Sync {\n    var poll: Task<Void, Never>?\n    deinit { poll?.cancel() }\n}\n"
                            + "struct Value { let task: Task<Void, Never> }"
                    ),
                ]
            )
        }
    }
#endif
