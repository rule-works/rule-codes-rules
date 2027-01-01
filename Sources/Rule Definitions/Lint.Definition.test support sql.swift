#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `test support sql`: Self {
            Self(
                Rule(
                    "test support sql",
                    statement: "A `Test Support` target builds fixtures through the store's contracts and seeds, and writes and runs "
                        + "no SQL itself.",
                    reason: "SQL of its own can make rows that the store never makes.",
                    basis: .judgement("X7"),
                    fix: "add a seed to the store, and call it.",
                    check: .detector(
                        sees: "every `#sql` and every call of an `execute`",
                        repair: .cheap
                    )
                ),
                applies: .target(ending: " Test Support"),
                examples: [
                    .breach(
                        "statement and execute",
                        at: "Sources/Census Test Support/Seed.swift",
                        count: 2,
                        """
                        import SQLite
                        func seed(_ db: SQLite.Connection) throws {
                          try #sql("INSERT INTO notes VALUES (1)").execute(db)
                        }
                        """
                    ),
                    .passes("through the contract", at: "Sources/Census Test Support/Seed.swift", "func seed(_ store: Census.Store) async throws { try await store.add(.fixture) }"),
                    .outside("in a store", at: "Sources/Census Store/Query.swift", "let all = #sql(\"SELECT 1\")"),
                ]
            )
        }
    }
#endif
