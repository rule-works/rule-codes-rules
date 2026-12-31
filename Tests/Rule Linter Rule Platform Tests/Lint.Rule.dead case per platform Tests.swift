#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Platform

    extension `Lint.Rule Tests` {
        @Suite
        struct `dead case per platform Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`dead case per platform Tests` {
        static func findings(
            in source: Swift::String,
            file: Swift::String = "test.swift"
        ) -> [Diagnostic
            .Record]
        {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`dead case per platform`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`dead case per platform Tests`.Unit {
        @Test
        func `posix windows enum is flagged`() {
            let source = """
                public enum RawEncoding {
                    case posix
                    case windows
                }
                """
            let findings = `Lint.Rule Tests`.`dead case per platform Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "dead case per platform")
            }
        }

        @Test
        func `posix windows enum inside a public extension is flagged`() {
            let source = """
                public extension Foo {
                    enum RawEncoding {
                        case posix
                        case windows
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`dead case per platform Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `utf8 utf16 enum is flagged`() {
            let source = """
                public enum Encoding {
                    case utf8
                    case utf16
                }
                """
            let findings = `Lint.Rule Tests`.`dead case per platform Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`dead case per platform Tests`.`Edge Case` {
        @Test
        func `domain alternatives enum is NOT flagged`() {
            let source = """
                public enum URLScheme {
                    case http
                    case https
                    case ftp
                }
                """
            let findings = `Lint.Rule Tests`.`dead case per platform Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `internal enum is NOT flagged`() {
            let source = """
                internal enum RawEncoding {
                    case posix
                    case windows
                }
                """
            let findings = `Lint.Rule Tests`.`dead case per platform Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `platform pair plus an extra non-platform case still fires`() {
            let source = """
                public enum Encoding {
                    case posix
                    case windows
                    case unknown
                }
                """
            let findings = `Lint.Rule Tests`.`dead case per platform Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `open vocabulary with a catch-all String case is NOT flagged`() {
            let source = """
                public enum OperatingSystem: Hashable, Sendable, RawRepresentable, CustomStringConvertible {
                    case windows
                    case macOS
                    case linux
                    case other(String)
                }
                """
            let findings = `Lint.Rule Tests`.`dead case per platform Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `RawRepresentable without a catch-all is flagged`() {
            let source = """
                public enum Encoding: RawRepresentable {
                    case posix
                    case windows
                    case unknown
                }
                """
            let findings = `Lint.Rule Tests`.`dead case per platform Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `macOS linux pair is flagged`() {
            let source = """
                public enum Encoding {
                    case macOS
                    case linux
                }
                """
            let findings = `Lint.Rule Tests`.`dead case per platform Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `macOS windows pair is flagged`() {
            let source = """
                public enum Encoding {
                    case macOS
                    case windows
                }
                """
            let findings = `Lint.Rule Tests`.`dead case per platform Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `platform case guarded by member-position if os is flagged`() {
            let source = """
                public enum Encoding {
                    #if os(Windows)
                    case windows
                    #else
                    case posix
                    #endif
                }
                """
            let findings = `Lint.Rule Tests`.`dead case per platform Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`dead case per platform Tests` {
        @Test
        func `a vocabulary that is open, has one case or names no pair is not flagged`() {
            let source = """
                public enum A { case posix, windows; func f() {} }
                public enum B: RawRepresentable { case posix, windows; case other(String); var a: Int { 1 } }
                public enum C: RawRepresentable { case posix, windows; case other(Int) }
                public enum D: RawRepresentable { case posix, windows; case other(name: String); func f() {} }
                public enum E: String { case posix, windows }
                public enum F { case posix }
                public enum G { case posix, other }
                public enum H: Sendable { case posix; case Windows }
                enum I { case posix, windows }
                public enum J { }
                """
            let observation = Lint.Rule.`dead case per platform`.observe(Lint.Source.parsed(from: source, file: "test.swift"), .warning)
            #expect(observation.findings.map(\.location.line) == [1, 3, 4, 8])
        }
    }
#endif
