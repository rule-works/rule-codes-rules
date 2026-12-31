#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite struct `sparing Tests` {
            static let source = "public func f(a: Int, b: Int) {}\npublic func g(c: Int) {}\n"

            static func places(_ spans: [(Swift::Int, Swift::Int, Swift::Int, Swift::Int)]) -> [Swift::String] {
                let rule = Lint.Rule.`int public parameter`.sparing { _ in
                    spans.map { span in
                        (
                            start: SourceLocation(line: span.0, column: span.1, offset: 0, file: "a"), end: SourceLocation(line: span.2, column: span.3, offset: 0, file: "a")
                        )
                    }
                }
                return rule.observe(Lint.Source.parsed(from: source, file: "Sources/X/File.swift"), .warning).findings.map { "\($0.location.line):\($0.location.column)" }
            }

            @Test
            func `a finding from a span's start up to its end is spared`() {
                #expect(Self.places([]) == ["1:15", "1:23", "2:15"])
                #expect(Self.places([(1, 15, 1, 16)]) == ["1:23", "2:15"])
                #expect(Self.places([(1, 14, 1, 15)]) == ["1:15", "1:23", "2:15"])
                #expect(Self.places([(1, 16, 1, 23)]) == ["1:15", "1:23", "2:15"])
                #expect(Self.places([(1, 23, 2, 1)]) == ["1:15", "2:15"])
                #expect(Self.places([(1, 1, 3, 1)]).isEmpty)
            }

            @Test
            func `spans may overlap, touch and come in any order`() {
                #expect(Self.places([(2, 1, 2, 30), (1, 1, 1, 20), (1, 10, 1, 22)]) == ["1:23"])
                #expect(Self.places([(1, 1, 1, 30), (1, 2, 1, 3)]) == ["2:15"])
            }

            @Test
            func `a rule that finds nothing is not asked for spans`() {
                let rule = Lint.Rule.`int public parameter`.sparing { _ in
                    Issue.record("asked for spans")
                    return []
                }
                #expect(rule.observe(Lint.Source.parsed(from: "let a = 1", file: "Sources/X/File.swift"), .warning).findings.isEmpty)
            }
        }
    }
#endif
