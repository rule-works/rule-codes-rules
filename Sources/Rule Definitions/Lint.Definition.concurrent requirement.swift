#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `concurrent requirement`: Self {
            Self(
                Rule(
                    "concurrent requirement",
                    statement: "a requirement of an `@Interface` contract states what is asked, not where it runs.",
                    reason: nil,
                    basis: .judgement("IS7"),
                    fix: nil,
                    check: .detector(
                        sees: "`@concurrent` on a requirement of a protocol inside an `@Interface` struct; implementations are "
                            + "passed over",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach(
                        "in a contract",
                        at: "Sources/Census/Census.Client.swift",
                        "@Interface\npublic struct Client: Client.Interface {\n    public protocol Interface {\n"
                            + "        @concurrent func answers() async throws(Failure) -> [Answer]\n    }\n}"
                    ),
                    .passes(
                        "in an implementation",
                        at: "Sources/Census/Census.Client.swift",
                        "@Interface\npublic struct Client: Client.Interface {\n    public protocol Interface {\n"
                            + "        func answers() async throws(Failure) -> [Answer]\n    }\n}\n"
                            + "struct Live { @concurrent func answers() async throws(Failure) -> [Answer] { [] } }"
                    ),
                ]
            )
        }
    }
#endif
