#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `real clock`: Self {
            func test(_ body: String, trait: String = "") -> String { "@Test\(trait) func `a`() async throws {\n    \(body)\n}" }
            return Self(
                Rule(
                    "real clock",
                    statement: "A test waits on no real clock: it awaits the work, or advances a test clock.",
                    reason: "A wait of a fixed time is slow, and still a guess: on a busy machine the work may not be done yet.",
                    basis: .judgement("E4"),
                    fix: nil,
                    cases: [
                        .init(
                            "clock",
                            "`‹name›` is a real clock in a test. Pass a test clock and advance it, or await the task, the stream or the signal "
                                + "that says the work is done. Where real time is the subject, or nothing reports the moment, name the issue that "
                                + "says so on the test or its suite: `.bug(\"https://github.com/owner/name/issues/1\")`."
                        ),
                        .init(
                            "date",
                            "`‹name›` reads the real clock in a test, so each run sees another moment. Write a fixed date, or give the code a "
                                + "test clock. Where real time is the subject, name the issue that says so on the test or its suite: "
                                + "`.bug(\"https://github.com/owner/name/issues/1\")`."
                        ),
                        .init(
                            "sleep",
                            "`‹name›` waits a fixed time in a test: slow, and still a guess. Await the task, the stream or the signal that says "
                                + "the work is done, or advance a test clock. Where nothing reports the moment, name the issue that says so on the "
                                + "test or its suite: `.bug(\"https://github.com/owner/name/issues/1\")`."
                        ),
                        .init(
                            "measure",
                            "`measure` times code against the wall clock, so its answer is the machine's. Count the work instead (allocations, "
                                + "calls, steps), or time it in a benchmark."
                        ),
                    ],
                    check: .detector(
                        sees: "`ContinuousClock`, `SuspendingClock`, `DispatchTime.now`, `Task.sleep`, `Thread.sleep`, the system's `sleep`, `usleep` "
                            + "and `nanosleep`, `Date()` and `Date.now`, and XCTest's `measure` in a test target; live test targets, an upstream's file and a test or suite "
                            + "with a `.bug` that links an issue are passed over",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach("a real clock", at: "Tests/Fixture Tests/Poll Tests.swift", test("try await poll(on: ContinuousClock())")),
                    .breach("the date now", at: "Tests/Fixture Tests/Poll Tests.swift", test("let start = Date()")),
                    .passes("a fixed date", at: "Tests/Fixture Tests/Poll Tests.swift", test("let start = Date(timeIntervalSince1970: 0)")),
                    .breach("a sleep", at: "Tests/Fixture Tests/Poll Tests.swift", test("try await Task.sleep(for: .seconds(1))")),
                    .breach(
                        "a measured block",
                        at: "Tests/Fixture Tests/Poll Tests.swift",
                        "import XCTest\nfinal class A: XCTestCase { func testA() { measure { poll() } } }"
                    ),
                    .breach(
                        "a bug that links no issue",
                        at: "Tests/Fixture Tests/Poll Tests.swift",
                        test("try await Task.sleep(for: .seconds(1))", trait: "(.bug(id: 1))")
                    ),
                    .passes(
                        "a test that names its issue",
                        at: "Tests/Fixture Tests/Poll Tests.swift",
                        test("try await Task.sleep(for: .seconds(1))", trait: "(.bug(\"https://github.com/owner/name/issues/1\"))")
                    ),
                    .passes(
                        "a suite that names its issue",
                        at: "Tests/Fixture Tests/Poll Tests.swift",
                        "@Suite(.bug(\"https://github.com/owner/name/issues/1\")) struct Poll {\n    " + test("usleep(10)") + "\n}"
                    ),
                    .passes(
                        "a test clock",
                        at: "Tests/Fixture Tests/Poll Tests.swift",
                        test("let clock = Clock.Test()\n    let task = Task { try await poll(on: clock) }\n    clock.advance(by: .seconds(1))")
                    ),
                    .passes("live target", at: "Tests/Fixture Live Tests/Poll Tests.swift", test("try await Task.sleep(for: .seconds(1))")),
                    .passes("outside tests", at: "Sources/Fixture/Poll.swift", "let clock = ContinuousClock()"),
                ]
            )
        }
    }
#endif
