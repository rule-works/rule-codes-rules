#if Command
    import Lint
    import Lint_Place
    import Lint_Rule
    import Lint_Rule_Test_Support
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `contract shadow Tests` {
            @Test
            func `a type that repeats every operation of a contract is flagged, and one that lacks an operation is not`() {
                let observation = Lint.Rule.`contract shadow`.observation(
                    """
                    @Interface struct Client { protocol Interface { func a(); func b(x: Int); var c: Int { get } }; var a: () -> Void; var b: () -> Void }
                    @Interface struct Small { protocol Interface { func z() } }
                    enum Route { case a, b; case d }
                    enum Half { case a }
                    enum Tiny { case z }
                    struct Live { var a: () -> Void; let b: @Sendable () -> Void }
                    struct Dead { var a: () -> Void, b: Int }
                    struct Mixed { var a: () -> Void; var (b, c): (Int, Int); var d = 1; func b() {} }
                    """,
                    at: "Sources/Census/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (3, "`Route` repeats the operations of `Client`"),
                        (6, "`Live` repeats the operations of `Client`"),
                    ]) == []
                )
            }

            @Test
            func `of two contracts with the same operations the first by name is reported, and a nested type is measured`() {
                let observation = Lint.Rule.`contract shadow`.observation(
                    """
                    @Interface struct Zeta { protocol Interface { func a(); func b() } }
                    @Interface struct Alpha { protocol Interface { func a(); func b() } }
                    struct Outer { enum Route { case a, b } }
                    """,
                    at: "Sources/Census/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (3, "`Route` repeats the operations of `Alpha`")
                    ]) == []
                )
            }

            @Test
            func `a contract of another file is known by its operations, without their labels`() {
                let index = Lint.Source.Index(requirements: [
                    "Census.Client.Interface": ["a()", "b(x:)", "b(y:)"], "Census.Small.Interface": ["z(x:)", "z(y:)"], "Census.Other": ["a()", "b()"],
                ])
                let source = "enum Route { case a, b }\nenum Tiny { case z }"
                let findings = Lint.Rule.`contract shadow`.observe(Lint.Source.parsed(from: source, file: "Sources/Census/A.swift", index: index), .warning).findings
                #expect(findings.differing(from: [(1, "`Route` repeats the operations of `Census.Client`")]) == [])
            }

            @Test
            func `without a contract nothing is a shadow`() {
                let observation = Lint.Rule.`contract shadow`.observation(
                    """
                    enum Route { case a, b }
                    """,
                    at: "Sources/Census/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(observation.findings.map(\.message) == [])
            }

            @Test
            func `the controls hold`() {
                for outcome in Lint.Rule.`contract shadow`.outcomes() {
                    #expect(outcome.holds, "\(outcome)")
                }
            }
        }
    }
#endif
