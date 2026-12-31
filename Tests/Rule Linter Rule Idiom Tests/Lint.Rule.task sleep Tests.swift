#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Idiom

    extension `Lint.Rule Tests` {
        @Suite struct `task sleep Tests` {
            static func findings(_ source: Swift.String, file: Swift.String = "Sources/Poller/Poll.swift") -> Int {
                Lint.Rule.`task sleep`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings.count
            }

            @Test func `Task.sleep and Thread.sleep in sources are findings`() {
                #expect(Self.findings("func f() async throws { try await Task.sleep(for: .seconds(1)) }") == 1)
                #expect(Self.findings("func f() async throws { try await Task.sleep(nanoseconds: 1) }") == 1)
                #expect(Self.findings("func f() { Thread.sleep(forTimeInterval: 1) }") == 1)
            }

            @Test func `a clock passed in and an unrelated sleep are not`() {
                #expect(Self.findings("func f<C: Clock<Duration>>(clock: C) async throws { try await clock.sleep(for: .seconds(1)) }") == 0)
                #expect(Self.findings("func f() async throws { try await other.Task.sleep(for: .seconds(1)) }") == 0)
            }

            @Test func `a wait on real time in a test is not a finding, and in sources it is a warning`() {
                func severities(_ source: Swift.String, _ file: Swift.String) -> [Diagnostic.Severity] {
                    Lint.Rule.`task sleep`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings.map(\.severity)
                }
                let sleep = "func f() async throws { try await Task.sleep(for: .seconds(1)) }"
                #expect(severities(sleep, "Tests/Poller Tests/Poll.swift") == [])
                #expect(severities("func f() { usleep(5); queue.wait(timeout: .now()) }", "Tests/Poller Tests/Poll.swift") == [])
                #expect(severities(sleep, "Tests/Poller Live Tests/Poll.swift") == [])
                #expect(severities(sleep, "Sources/Poller/Poll.swift") == [.warning])
            }

            @Test func `Task.yield in a test and in plain sources is a finding`() {
                let test = "Tests/Poller Tests/Poll Tests.swift"
                #expect(Self.findings("@Test func f() async { await Task.yield() }", file: test) == 1)
                #expect(Self.findings("@Test func f() async { for _ in 0..<10 { await Task.yield() } }", file: test) == 1)
                #expect(Self.findings("func settle() async { await Task.yield() }") == 1)
                #expect(Self.findings("struct S: AsyncIteratorProtocol { func f() async { await Task.yield() } }", file: test) == 1)
            }

            @Test func `Task.yield in an async sequence, iterator or executor implementation is not`() {
                #expect(Self.findings("struct S: AsyncSequence { func f() async { await Task.yield() } }") == 0)
                #expect(Self.findings("extension S.Iterator: AsyncIteratorProtocol { mutating func next() async -> Int? { await Task.yield(); return nil } }") == 0)
                #expect(Self.findings("final class E: SerialExecutor { func run() async { await Task.yield() } }") == 0)
                #expect(Self.findings("@Test func f() async { await store.send(.x).value }", file: "Tests/Poller Tests/Poll Tests.swift") == 0)
            }

            @Test func `Task.yield in a task with an executor preference is not a finding`() {
                let test = "Tests/Poller Tests/Poll Tests.swift"
                #expect(Self.findings("func f() { Task(executorPreference: e) { for _ in 0..<8 { await Task.yield() } } }", file: test) == 0)
                #expect(Self.findings("func f() { group.addTask(executorPreference: pool) { await Task.yield() } }", file: test) == 0)
                #expect(Self.findings("func f() { Task(executorPreference: e, operation: { await Task.yield() }) }", file: test) == 0)
                #expect(Self.findings("func f() { Task(executorPreference: e) { Task { await Task.yield() } } }", file: test) == 1)
                #expect(Self.findings("func f() { Task { await Task.yield() } }", file: test) == 1)
            }

            @Test func `the rule's controls hold`() {
                for outcome in Lint.Rule.`task sleep`.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }
        }
    }

    extension `Lint.Rule Tests`.`task sleep Tests` {
        @Test(arguments: [
            ("Scripts/A.swift", 0), ("/w/p/Sources/A/A.swift", 1), ("/w/p/Tests/A Tests/A.swift", 0), ("Sources/A Live Tests/A.swift", 1),
        ])
        func `a sleep is read in Sources alone`(file: Swift.String, count: Int) {
            #expect(Self.findings("func f() async { await Task.sleep(1) }", file: file) == count)
        }

        @Test(arguments: [
            ("Tests/A Tests/A Live Tests", 1), ("Tests/A Live Tests/A.swift", 0), ("/w/p/Tests/A Live Tests/A.swift", 0), ("/w/p/Tests/A Tests/A.swift", 1),
        ])
        func `a yield is read in tests that are not live`(file: Swift.String, count: Int) {
            #expect(Self.findings("func f() async { await Task.yield() }", file: file) == count)
        }

        @Test(arguments: [
            ("Task.cancel()", 0), ("Thread.yield()", 0), ("Other.sleep(1)", 0), ("Other.yield()", 0), ("yield()", 0), (".sleep(1)", 0),
            ("Task(executorPreference: e, operation: run { Task.yield() })", 1),
            ("Task(priority: .high) { Task.yield() }", 1),
            ("[1].map { Task.yield() }", 1),
            ("let g = { Task.yield() }", 1),
            ("Task(executorPreference: e, f: [{ Task.yield() }])", 1),
        ])
        func `only the closure given to a preferred executor may yield`(statement: Swift.String, count: Int) {
            #expect(Self.findings("func f() async { \(statement) }") == count)
        }

        @Test(arguments: [
            ("struct S: Concurrency.AsyncSequence { func f() { Task.yield() } }", 0), ("struct S: Other { func f() { Task.yield() } }", 1),
            ("struct S { func f() { Task.yield() } }", 1), ("struct S: TaskExecutor { struct T { func f() { Task.yield() } } }", 0),
            ("protocol P: AsyncSequence {}\nstruct S: P { func f() { Task.yield() } }", 0),
            ("struct S: AsyncSequence {}\nextension S { func f() { Task.yield() } }", 0),
        ])
        func `a type that yields as its protocol asks is found through its extensions and protocols`(source: Swift.String, count: Int) {
            #expect(Self.findings(source) == count)
        }
    }
#endif
