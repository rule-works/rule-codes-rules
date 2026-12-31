#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `main actor in root Tests` {
            @Test
            func `MainActor on a function, a property and a closure in a root target is flagged`() {
                let findings = Lint.Rule.`main actor in root`.findings(
                    """
                    struct Survey {
                        @MainActor func open() {}
                        @MainActor var title: String { "" }
                        let run: @MainActor () -> Void
                    }
                    """,
                    at: "Sources/Census Feature/Survey.swift"
                )
                #expect(findings.count == 3)
            }

            @Test
            func `a root target named for SwiftUI is judged`() {
                let findings = Lint.Rule.`main actor in root`.findings(
                    "@MainActor struct SurveyView {}",
                    at: "Sources/Census SwiftUI/SurveyView.swift"
                )
                #expect(findings.count == 1)
            }

            @Test
            func `an app leaf's SwiftUI target is exempt`() {
                let observation = Lint.Rule.`main actor in root`.observation(
                    "@MainActor struct SurveyView {}",
                    at: "census-app/Sources/Census SwiftUI/SurveyView.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }

            @Test
            func `the attribute is flagged on every declaration, and a call to the actor is not`() {
                let observation = Lint.Rule.`main actor in root`.observation(
                    """
                    @MainActor func a() {}
                    let b = MainActor.shared
                    func c() async { await MainActor.run {} }
                    struct D { @MainActor var e: Int }
                    """,
                    at: "Sources/Census/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "`Census` writes `@MainActor`"),
                        (4, "`Census` writes `@MainActor`"),
                    ]) == []
                )
            }

            @Test
            func `the main actor in a test is not measured`() {
                let observation = Lint.Rule.`main actor in root`.observation(
                    """
                    @MainActor func a() {}
                    """,
                    at: "Tests/Census Tests/A.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }
        }
    }
#endif
