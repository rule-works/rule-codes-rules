#if Command
    import Lint
    import Lint_Place
    import Lint_Rule
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `preconcurrency import Tests` {
            @Test
            func `only an import with the attribute is flagged`() {
                let observation = Lint.Rule.`preconcurrency import`.observation(
                    """
                    @preconcurrency import AVFoundation
                    @_exported import Census
                    import A
                    @preconcurrency struct B {}
                    let x = 1
                    """,
                    at: "Sources/Census/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "`AVFoundation` is imported so")
                    ]) == []
                )
            }

            @Test
            func `the controls hold`() {
                for outcome in Lint.Rule.`preconcurrency import`.outcomes() {
                    #expect(outcome.holds, "\(outcome)")
                }
            }
        }
    }
#endif
