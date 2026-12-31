#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Structure
    import Lint_Rule_Test_Support
    import Lint_Rule_Testing
    import Testing

    @testable import Rule_Linter_Rule_Structure

    extension `Lint.Rule Tests` {

        @Suite
        struct `forbidden license header Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}

            @Test
            func `complete header produces automatic dirty to clean repair`() {
                let source = """
                    // Copyright (c) 2026 Example
                    // Licensed under Apache License v2.0

                    struct Value {}
                    """
                let parsed = Lint.Source.parsed(from: source, file: "Sources/Value.swift")
                #expect(
                    Lint.Rule.`forbidden license header`.observe(parsed, .error).findings.count == 1
                )
                guard let rewritten = Lint.Rule.`forbidden license header`.rewritten(parsed) else {
                    Issue.record("expected an automatic removal")
                    return
                }
                let clean = Lint.Source.parsed(from: rewritten, file: "Sources/Value.swift")
                #expect(Lint.Rule.`forbidden license header`.observe(clean, .error).findings.isEmpty)
            }

            @Test
            func `partial header produces a typed repair refusal`() {
                let source = "// Licensed under Apache License v2.0\nstruct Value {}"
                let parsed = Lint.Source.parsed(from: source, file: "Sources/Value.swift")
                #expect(
                    Lint.Rule.`forbidden license header`.observe(parsed, .error).findings.count == 1
                )
                guard case .refused = Lint.Rule.`forbidden license header`.repair(parsed) else {
                    Issue.record("expected a typed refusal")
                    return
                }
            }

            @Test
            func `ordinary leading comment is clean`() {
                let parsed = Lint.Source.parsed(
                    from: "// Implementation note\nstruct Value {}",
                    file: "Sources/Value.swift"
                )
                #expect(Lint.Rule.`forbidden license header`.observe(parsed, .error).findings.isEmpty)
            }
        }
    }

    extension `Lint.Rule Tests`.`forbidden license header Tests`.`Edge Case` {
        @Test
        func `a source without a header has no repair`() {
            let parsed = Lint.Source.parsed(from: "// Note\nstruct Value {}", file: "Sources/Value.swift")
            #expect(Lint.Rule.`forbidden license header`.repair(parsed) == .unchanged)
        }

        @Test
        func `a header below the tools version is found on its own line`() {
            let source = """
                // swift-tools-version: 6.2
                // Copyright (c) 2026 Example
                // Licensed under Apache License v2.0

                struct Value {}
                """
            let parsed = Lint.Source.parsed(from: source, file: "Sources/Value.swift")
            let findings = Lint.Rule.`forbidden license header`.observe(parsed, .error).findings
            #expect(findings.map(\.location.line) == [2])
        }
    }
#endif
