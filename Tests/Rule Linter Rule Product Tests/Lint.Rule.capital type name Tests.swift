#if Command
    import Lint
    import Lint_Place
    import Lint_Rule
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `capital type name Tests` {
            @Test
            func `a name in capitals is flagged where it is declared at the top`() {
                let observation = Lint.Rule.`capital type name`.observation(
                    """
                    enum API {}
                    struct HTML2 {}
                    protocol MCP {}
                    struct A {}
                    struct Page {}
                    typealias URL = Int
                    extension API { struct CSS {} }
                    print(1)
                    enum AB {}
                    """,
                    at: "Sources/Census/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "Rename `API`"),
                        (2, "Rename `HTML2`"),
                        (3, "Rename `MCP`"),
                        (9, "Rename `AB`"),
                    ]) == []
                )
            }

            @Test
            func `a name in capitals in a test is not flagged`() {
                let observation = Lint.Rule.`capital type name`.observation(
                    """
                    enum API {}
                    """,
                    at: "Tests/Census Tests/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(observation.findings.map(\.message) == [])
            }

            @Test
            func `a name in capitals outside a target is not flagged`() {
                let observation = Lint.Rule.`capital type name`.observation(
                    """
                    enum API {}
                    """,
                    at: "A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(observation.findings.map(\.message) == [])
            }

            @Test
            func `the controls hold`() {
                for outcome in Lint.Rule.`capital type name`.outcomes() {
                    #expect(outcome.holds, "\(outcome)")
                }
            }
        }
    }
#endif
