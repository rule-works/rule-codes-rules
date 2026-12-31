#if Command
    import Lint
    import Lint_Place
    import Lint_Rule
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `concurrent requirement Tests` {
            @Test
            func `only a requirement of a contract is flagged for being concurrent`() {
                let observation = Lint.Rule.`concurrent requirement`.observation(
                    """
                    @Interface public struct Client {
                        public protocol Interface {
                            @concurrent func a() async
                            @discardableResult func b() async
                            var c: Int { get }
                        }
                        @concurrent func d() async {}
                    }
                    @Other struct Else { protocol Interface { @concurrent func e() async } }
                    struct Plain { protocol Interface { @concurrent func e() async } }
                    """,
                    at: "Sources/Census/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (3, "`a` is `@concurrent`")
                    ]) == []
                )
            }

            @Test
            func `the controls hold`() {
                for outcome in Lint.Rule.`concurrent requirement`.outcomes() {
                    #expect(outcome.holds, "\(outcome)")
                }
            }
        }
    }
#endif
