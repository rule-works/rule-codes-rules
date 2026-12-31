#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `ambient input Tests` {
            @Test
            func `each clock, identifier and generator made in a root target is flagged`() {
                let findings = Lint.Rule.`ambient input`.findings(
                    """
                    var generator = SystemRandomNumberGenerator()
                    let clock = ContinuousClock()
                    let id = Foundation.UUID()
                    let pick = [1, 2].randomElement(using: &generator)
                    let at = Date(timeIntervalSince1970: 0)
                    """,
                    at: "Sources/Census Store/Store.swift"
                )
                #expect(findings.count == 3)
            }

            @Test
            func `a test's own input is counted as a note, in a product and in a library`() {
                for rule in [Lint.Rule.`ambient input`, .`ambient input in tests`] {
                    let findings = rule.observation("let now = Date()", at: "Tests/Census Tests/T.swift").findings
                    #expect(findings.map(\.severity) == [.note])
                    #expect(findings.map(\.identifier) == ["ambient input"])
                }
            }

            @Test(arguments: [
                ("let sum = (0..<100).map { _ in Double.random(in: 0...1) }.reduce(0, +); #expect(sum < 100)", 1),
                ("let order = [1, 2].shuffled(); #expect(sort(order) == [1, 2])", 1),
                ("var system = SystemRandomNumberGenerator(); #expect(draw(using: &system) < 6)", 1),
                ("let host = ProcessInfo.processInfo.environment[\"HOST\"] ?? \"localhost\"; #expect(Client(host).answers)", 1),
                ("let number = UInt64.random(in: 0...9); let name = \"scratch-\\(number)\"; write(name)", 0),
                ("let number = UInt64.random(in: 0...9); write(\"scratch-\\(number)\"); #expect(number.isValid)", 1),
                ("let folder = root.appending(path: UUID().uuidString); write(folder)", 0),
                ("let number = UInt64.random(in: 0...9).rounded(); let name = \"scratch-\\(number)\"; write(name)", 0),
                ("let number = UInt64.random(in: 0...9).words[0]; let name = \"scratch-\\(number)\"; write(name)", 0),
                ("let clock = ContinuousClock(); let start = clock.now; #expect(SuspendingClock.now > start)", 0),
                ("#expect(render(PostgreSQL.Math.random(in: 1...6)) == \"random(1, 6)\")", 0),
                ("let nonce = Self.random(12); #expect(seal(nonce).count == 12)", 0),
                ("let path = Environment.read(\"PATH\"); #expect(path != nil)", 0),
                ("guard getenv(\"HOST\") != nil else { return }; #expect(Client().answers)", 0),
            ])
            func `a test's input is judged where it can change the result`(body: Swift::String, count: Swift::Int) {
                let source = "@Test func `runs`() { \(body) }"
                #expect(Lint.Rule.`ambient input in tests`.observation(source, at: "Tests/Census Tests/T.swift").findings.count == count)
            }

            @Test
            func `a value read once and used only as the condition of tests is not judged`() {
                let source = """
                    @Suite struct S {
                        static let enabled = getenv("HOST") != nil
                        @Test(.enabled(if: Self.enabled)) func `runs`() {}
                    }
                    """
                #expect(Lint.Rule.`ambient input in tests`.observation(source, at: "Tests/Census Tests/T.swift").findings.isEmpty)
            }

            @Test
            func `a clock, a date, a draw and an identifier of its own are flagged under every spelling`() {
                let observation = Lint.Rule.`ambient input`.observation(
                    """
                    let a = Date()
                    let b = Date.init()
                    let c = Date(timeIntervalSinceNow: 1)
                    let d = Date(timeIntervalSince1970: 1)
                    let e = Date.now
                    let f = ContinuousClock.Instant.now
                    let g = x.now
                    let h = Date.distantPast
                    let i: SystemRandomNumberGenerator = SystemRandomNumberGenerator()
                    let j = Int.random(in: 0...1)
                    let k = Int.random(in: 0...1, using: &z)
                    let l = [1].shuffled()
                    let m = UUID()
                    let n = UUID(uuidString: "a")
                    let o = Foundation.Date(timeIntervalSinceNow: 1)
                    let p = ContinuousClock { x }
                    let q = draw.random(1, by: 2)
                    """,
                    at: "Sources/Census/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "`Date()` in `Census` makes its own"),
                        (2, "`Date()` in `Census` makes its own"),
                        (3, "`Date(timeIntervalSinceNow:)` in `Census` makes its own"),
                        (5, "`Date.now` in `Census` makes its own"),
                        (6, "`ContinuousClock.Instant.now` in `Census` makes its own"),
                        (9, "`SystemRandomNumberGenerator` in `Census` makes its own"),
                        (9, "`SystemRandomNumberGenerator` in `Census` makes its own"),
                        (10, "`.random(in:)` in `Census` makes its own"),
                        (12, "`.shuffled()` in `Census` makes its own"),
                        (13, "`UUID()` in `Census` makes its own"),
                        (15, "`Date(timeIntervalSinceNow:)` in `Census` makes its own"),
                        (17, "`.random(_:by:)` in `Census` makes its own"),
                    ]) == []
                )
            }

            @Test
            func `a leaf may read the clock`() {
                let observation = Lint.Rule.`ambient input`.observation(
                    """
                    let a = Date()
                    """,
                    at: "leaf/Sources/Census App/A.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }

            @Test
            func `a test that makes its own time or chance is flagged unless only a unique text is made of it`() {
                let observation = Lint.Rule.`ambient input in tests`.observation(
                    #"""
                    @Test func a() { let now = Date(); f(now) }
                    @Test func b() { let now = Date.now; f(now) }
                    @Test func c() { var g = SystemRandomNumberGenerator(); f(&g) }
                    @Test func d() { let g: SystemRandomNumberGenerator = x }
                    @Test func e() { f(.random(in: 0...1)) }
                    @Test func f() { f(Int.random(in: 0...1), Swift.Double.random(in: 0...1)) }
                    @Test func g() { f(Card.random(in: deck)) }
                    @Test func h() { f(UUID(), ContinuousClock(), SuspendingClock.now) }
                    @Test func i() { let s = "\(Date())"; let t = String(Int.random(in: 0...1)); f(s, t) }
                    @Test func j() { let n = Int.random(in: 0...1); f("\(n)", n.description, Swift.String(n)) }
                    @Test func k() { let n = Int.random(in: 0...1); f("\(n)", n) }
                    @Test func l() { let n = Int.random(in: 0...1) }
                    @Test func m() { f([1].shuffled().first) }
                    @Test func n() { f(random(in: 0...1)) }
                    @Test func o() { let n = try! [1].randomElement()!; f("\(n)") }
                    @Test func p() { let (a, b) = (Date(), 1) }
                    @Test func q() { let n = Int.random(in: 0...1); f("\(n)"); f(x.n) }
                    struct S { let n = Int.random(in: 0...1); func r() { f("\(n)") } }
                    """#,
                    at: "Tests/Census Tests/A Tests.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "`Date()` makes its own"),
                        (2, "`Date.now` makes its own"),
                        (3, "`SystemRandomNumberGenerator` makes its own"),
                        (4, "`SystemRandomNumberGenerator` makes its own"),
                        (5, "`.random(in:)` makes its own"),
                        (6, "`.random(in:)` makes its own"),
                        (6, "`.random(in:)` makes its own"),
                        (11, "`.random(in:)` makes its own"),
                        (12, "`.random(in:)` makes its own"),
                        (13, "`.shuffled()` makes its own"),
                        (16, "`Date()` makes its own"),
                        (17, "`.random(in:)` makes its own"),
                        (18, "`.random(in:)` makes its own"),
                    ]) == []
                )
            }

            @Test
            func `a test may read the environment only to say what holds or whether it runs`() {
                let observation = Lint.Rule.`ambient input in tests`.observation(
                    """
                    @Test func a() { let host = getenv("A"); f(host) }
                    @Test func b() { let host = Environment.read("A"); #expect(host == nil) }
                    @Test func c() { #expect(getenv("A") == nil) }
                    @Test func d() { #require(String(getenv("A")) == nil) }
                    @Test func e() { #expect(f(getenv("A"))) }
                    @Test func f() { #expect(g { getenv("A") }) }
                    @Test(.enabled(if: getenv("A") != nil)) func g() {}
                    @Test func h() { guard let host = getenv("A") else { return } }
                    @Test func i() { guard let host = getenv("A") else { fatalError() } }
                    @Test func j() { f(ProcessInfo.processInfo.environment["A"]) }
                    @Test func k() { let all = ProcessInfo.processInfo.environment; #expect(all["A"] == nil) }
                    @Test func l() { f(shell.environment["A"]) }
                    struct S { let host = getenv("A") }
                    @Test func m() { #other(getenv("A")) }
                    let top = getenv("A")
                    @Test func n() { let run = { let host = getenv("A"); #expect(host == nil) } }
                    @Test func o() { switch x { case 1: let host = getenv("A"); #expect(host == nil)
                     default: f(host) } }
                    var p: Int { let host = getenv("A"); #expect(host == nil); return 1 }
                    """,
                    at: "Tests/Census Tests/A Tests.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "`getenv(…)` makes its own"),
                        (5, "`getenv(…)` makes its own"),
                        (6, "`getenv(…)` makes its own"),
                        (9, "`getenv(…)` makes its own"),
                        (10, "`ProcessInfo.processInfo.environment` makes its own"),
                        (13, "`getenv(…)` makes its own"),
                        (14, "`getenv(…)` makes its own"),
                        (15, "`getenv(…)` makes its own"),
                    ]) == []
                )
            }

            @Test
            func `a live test may read the clock`() {
                let observation = Lint.Rule.`ambient input in tests`.observation(
                    """
                    let a = Date()
                    """,
                    at: "Tests/Census Live Tests/A Tests.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(observation.findings.map(\.message) == [])
            }

            @Test
            func `a source is not measured as a test`() {
                let observation = Lint.Rule.`ambient input in tests`.observation(
                    """
                    let a = Date()
                    """,
                    at: "Sources/Census/A.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }
        }
    }
#endif
