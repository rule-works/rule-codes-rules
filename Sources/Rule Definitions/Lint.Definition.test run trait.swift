#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `test run trait`: Self {
            Self(
                Rule(
                    "test run trait",
                    statement: "a test runs in every build and environment, with `.optimized` for one that holds only in an optimized build, "
                        + "`.hang` as its only time limit and without `.serialized`; a longer limit or `.serialized` that cannot go stands beside "
                        + "a `.bug` that links its issue.",
                    reason: nil,
                    basis: .judgement(nil),
                    fix: nil,
                    cases: [
                        .init(
                            "build mode",
                            "the build mode decides whether these tests are compiled, so one of the two builds never sees them. A test "
                                + "that holds only in an optimized build takes `.optimized` in place of the condition, which compiles it in "
                                + "every build and names it where it is skipped. It is in the product `Standard Library Extensions Test "
                                + "Support` of rule-codes/standard-library-extensions. An allocation count belongs in `Tests/Allocations`."
                        ),
                        .init(
                            "time limit",
                            "`.timeLimit` gives this test a limit of its own, which fails a sound test on a busy machine. Write `.hang` "
                                + "in its place: one limit for every test, there only to end a test that hangs. It is in the product "
                                + "`Standard Library Extensions Test Support` of rule-codes/standard-library-extensions."
                        ),
                        .init(
                            "time limit kept",
                            "`.timeLimit` gives this test a limit of its own, which `rule codes lint --fix` leaves: ‹reason›. Write "
                                + "`.hang` in its place, from the product `Standard Library Extensions Test Support` of "
                                + "rule-codes/standard-library-extensions, or make the test short enough for it. A test that "
                                + "takes longer than `.hang` allows keeps its limit with "
                                + "`.bug(\"https://github.com/owner/name/issues/1\")` on the same `@Test` or `@Suite`."
                        ),
                        .init(
                            "serialized",
                            "`.serialized` hides state that tests share. Give each test its own value, and remove it. Where it cannot "
                                + "go, say why in an issue and link it with `.bug(\"https://github.com/owner/name/issues/1\")` on the "
                                + "same `@Test` or `@Suite`."
                        ),
                        .init(
                            "environment",
                            "the environment decides whether this test runs, so a run that skips it still passes. A test on a real system "
                                + "goes in the owner's live test target; every other test always runs."
                        ),
                    ],
                    check: .detector(
                        sees: "`.timeLimit`, `.serialized` and environment-read `.enabled` or `.disabled` on a `@Test` or `@Suite`, and a `DEBUG` "
                            + "condition around tests; under `Tests/Allocations`, whose generated suite watches each test, only `.timeLimit`; `.hang`, "
                            + "`.optimized` and live test targets are passed over, as are `.serialized` and a limit longer than `.hang` beside a "
                            + "`.bug` that links an issue",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach(
                        "time limit and serialized",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        count: 2,
                        "@Suite(.serialized) struct `Stack Tests` { @Test(.timeLimit(.minutes(1))) func `a`() {} }"
                    ),
                    .breach(
                        "a limit longer than the one against a hang",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        "@Test(.timeLimit(.minutes(30))) func `a`() {}"
                    ),
                    .passes(
                        "a longer limit and serialized that cannot go",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        "@Suite(.serialized, .bug(\"https://github.com/owner/name/issues/1\")) struct `Stack Tests` {\n"
                            + "    @Test(.timeLimit(.minutes(30)), .bug(\"https://github.com/owner/name/issues/1\")) func `a`() {}\n}"
                    ),
                    .passes(
                        "the limit against a hang",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        "import Standard_Library_Extensions_Test_Support\n@Suite(.hang) struct `Stack Tests` { @Test(.hang) func `a`() {} }"
                    ),
                    .passes(
                        "only in an optimized build",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        "import Standard_Library_Extensions_Test_Support\n@Test(.optimized) func `a`() {}"
                    ),
                    .breach(
                        "switched by the environment",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        "let live = ProcessInfo.processInfo.environment[\"LIVE\"] != nil\n@Test(.enabled(if: live)) func `a`() {}"
                    ),
                    .breach(
                        "switched by the build mode",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        "#if !DEBUG\n@Test func `a`() {}\n#endif"
                    ),
                    .passes(
                        "platform condition",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        "#if os(Linux)\n@Test func `a`() {}\n#endif"
                    ),
                    .passes(
                        "live target",
                        at: "Tests/Fixture Live Tests/Stack Tests.swift",
                        "@Suite(.serialized, .timeLimit(.minutes(1))) struct `Stack Tests` {}"
                    ),
                ]
            )
        }
    }
#endif
