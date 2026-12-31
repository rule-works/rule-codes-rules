#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Lint_Rule_Testing
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Framework

    extension `Lint.Rule Tests` {
        @Suite
        struct `suite categories fix Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`suite categories fix Tests` {
        static func fixed(_ source: String, file: String = "test.swift") -> String? {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`suite categories`.rewritten(parsed)
        }

        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`suite categories`.observe(parsed, .warning).findings
        }

        static func roundTrips(
            _ source: String,
            sourceLocation: Testing.SourceLocation = #_sourceLocation
        ) {
            #expect(
                !findings(in: source).isEmpty,
                "fixture must fire before it can round-trip",
                sourceLocation: sourceLocation
            )
            guard let output = fixed(source) else {
                Issue.record("expected a rewrite", sourceLocation: sourceLocation)
                return
            }
            #expect(
                !Parser.parse(source: output).hasError,
                "rewrite must parse: \(output)",
                sourceLocation: sourceLocation
            )
            #expect(
                findings(in: output).isEmpty,
                "rewrite must re-lint clean: \(output)",
                sourceLocation: sourceLocation
            )
        }

        static func declines(
            _ source: String,
            sourceLocation: Testing.SourceLocation = #_sourceLocation
        ) {
            #expect(!findings(in: source).isEmpty, sourceLocation: sourceLocation)
            #expect(fixed(source) == nil, sourceLocation: sourceLocation)
        }

        static func occurrenceCount(of needle: String, in haystack: String) -> Int {
            haystack.split(separator: "\n", omittingEmptySubsequences: false)
                .map { line in line.drop { $0 == " " || $0 == "\t" }.reversed() }
                .map { reversed in Swift::String(reversed.drop { $0 == " " || $0 == "\t" }.reversed()) }
                .filter { $0 == needle }
                .count
        }
    }

    extension `Lint.Rule Tests`.`suite categories fix Tests`.Unit {
        @Test
        func `all three categories missing are all appended`() {
            let source = """
                @Suite
                struct `Foo Tests` {
                }
                """
            `Lint.Rule Tests`.`suite categories fix Tests`.roundTrips(source)
            let output = `Lint.Rule Tests`.`suite categories fix Tests`.fixed(source)
            #expect(output?.contains("@Suite struct Unit {}") == true)
            #expect(output?.contains("@Suite struct `Edge Case` {}") == true)
            #expect(output?.contains("@Suite struct Integration {}") == true)
        }

        @Test
        func `only the one missing category is appended`() {
            let source = """
                @Suite
                struct `Foo Tests` {
                    @Suite struct Unit {}
                    @Suite struct `Edge Case` {}
                }
                """
            `Lint.Rule Tests`.`suite categories fix Tests`.roundTrips(source)
            let output = `Lint.Rule Tests`.`suite categories fix Tests`.fixed(source)
            #expect(output?.contains("@Suite struct Integration {}") == true)
            let count = output.map {
                `Lint.Rule Tests`.`suite categories fix Tests`.occurrenceCount(
                    of: "@Suite struct Unit {}",
                    in: $0
                )
            }
            #expect(count == 1)
        }

        @Test
        func `an extra Performance sub-suite is preserved alongside the appended category`() {
            let source = """
                @Suite
                struct `Foo Tests` {
                    @Suite struct Unit {}
                    @Suite struct `Edge Case` {}
                    @Suite(.serialized) struct Performance {}
                }
                """
            `Lint.Rule Tests`.`suite categories fix Tests`.roundTrips(source)
            let output = `Lint.Rule Tests`.`suite categories fix Tests`.fixed(source)
            #expect(output?.contains("@Suite struct Integration {}") == true)
            #expect(output?.contains("@Suite(.serialized) struct Performance {}") == true)
        }

        @Test
        func `the house suite idiom - extension-declared suite - is fixed in place`() {
            let source = """
                extension Lint.Rule {
                    @Suite
                    struct `Foo Tests` {
                        @Suite struct Unit {}
                    }
                }
                """
            `Lint.Rule Tests`.`suite categories fix Tests`.roundTrips(source)
            let output = `Lint.Rule Tests`.`suite categories fix Tests`.fixed(source)
            #expect(output?.contains("@Suite struct `Edge Case` {}") == true)
            #expect(output?.contains("@Suite struct Integration {}") == true)
        }

        @Test
        func `the qualified @Testing_Suite spelling is fixed on the same terms as the bare spelling`() {
            let source = """
                @Testing.Suite
                struct `Foo Tests` {
                    @Suite struct Unit {}
                }
                """
            `Lint.Rule Tests`.`suite categories fix Tests`.roundTrips(source)
            let output = `Lint.Rule Tests`.`suite categories fix Tests`.fixed(source)
            #expect(output?.contains("@Suite struct `Edge Case` {}") == true)
            #expect(output?.contains("@Suite struct Integration {}") == true)
        }
    }

    extension `Lint.Rule Tests`.`suite categories fix Tests`.`Edge Case` {
        @Test
        func `an already-compliant suite is not rewritten`() {
            let source = """
                @Suite
                struct `Foo Tests` {
                    @Suite struct Unit {}
                    @Suite struct `Edge Case` {}
                    @Suite struct Integration {}
                }
                """
            #expect(`Lint.Rule Tests`.`suite categories fix Tests`.findings(in: source).isEmpty)
            #expect(`Lint.Rule Tests`.`suite categories fix Tests`.fixed(source) == nil)
        }

        @Test
        func `an if-guarded member anywhere in the suite refuses - #if collision is possible`() {
            `Lint.Rule Tests`.`suite categories fix Tests`.declines(
                """
                @Suite
                struct `Foo Tests` {
                    @Suite struct Unit {}
                    #if os(Linux)
                    @Suite struct `Edge Case` {}
                    #endif
                }
                """
            )
        }

        @Test
        func `an if-guarded member unrelated to the missing categories still refuses`() {
            `Lint.Rule Tests`.`suite categories fix Tests`.declines(
                """
                @Suite
                struct `Foo Tests` {
                    @Suite struct Unit {}
                    #if os(Linux)
                    @Test func platformSpecific() {}
                    #endif
                }
                """
            )
        }

        @Test
        func `a colliding non-Suite member of the same name refuses`() {
            `Lint.Rule Tests`.`suite categories fix Tests`.declines(
                """
                @Suite
                struct `Foo Tests` {
                    enum Unit {}
                }
                """
            )
        }

        @Test
        func `a colliding stored property of the same name refuses`() {
            `Lint.Rule Tests`.`suite categories fix Tests`.declines(
                """
                @Suite
                struct `Foo Tests` {
                    var Integration: Int = 0
                }
                """
            )
        }

        @Test
        func `a suite with a direct @Test member refuses`() {
            `Lint.Rule Tests`.`suite categories fix Tests`.declines(
                """
                @Suite
                struct `Foo Tests` {
                    @Test func basic() {}
                }
                """
            )
        }

        @Test
        func `a refused suite does not block an unrelated top-level suite's fix`() {
            let source = """
                @Suite
                struct Skipped {
                    #if os(Linux)
                    @Suite struct Unit {}
                    #endif
                }

                @Suite
                struct Fixed {
                    @Suite struct Unit {}
                }
                """
            #expect(`Lint.Rule Tests`.`suite categories fix Tests`.findings(in: source).count == 2)
            guard let output = `Lint.Rule Tests`.`suite categories fix Tests`.fixed(source) else {
                Issue.record("expected a partial rewrite")
                return
            }
            #expect(!Parser.parse(source: output).hasError)
            #expect(output.contains("struct Fixed"))
            let remaining = `Lint.Rule Tests`.`suite categories fix Tests`.findings(in: output)
            #expect(remaining.count == 1)
            if remaining.count == 1 {
                #expect(remaining[0].identifier == "suite categories")
            }
        }
    }

    extension `Lint.Rule Tests`.`suite categories fix Tests` {
        @Test
        func `a suite that holds a missing name in any form, or a test, is left`() {
            for member in [
                "typealias Unit = Int", "func Unit() {}", "var Unit = 1", "enum Unit {}", "case Unit", "@Test func a() {}", "@Testing.Test func a() {}",
                "#if A\nvar a = 1\n#endif",
            ] {
                Self.declines("@Suite struct Kit {\n\(member)\n}")
            }
        }

        @Test
        func `a suite with members of other names gets what is missing`() {
            for member in ["typealias A = Int", "func a() {}", "var (Unit, b) = (1, 2)", "case a", "@inlinable func a() {}", "init() {}", "#if A\n@Test\n#endif\nfunc a() {}"] {
                Self.roundTrips("@Suite struct Kit {\n\(member)\n}")
            }
        }

        @Test
        func `only a suite at the top that lacks a name is rewritten`() {
            #expect(Self.fixed("struct Kit {}\nenum Outer { @Suite struct Inner {} }\n") == nil)
            #expect(Self.fixed("@Suite struct Kit { @Suite struct Unit {}; @Suite struct `Edge Case` {}; @Suite struct Integration {} }\n") == nil)
        }
    }
#endif
