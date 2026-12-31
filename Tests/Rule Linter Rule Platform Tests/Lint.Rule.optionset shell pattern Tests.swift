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
        struct `optionset shell pattern Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`optionset shell pattern Tests` {
        static func findings(
            in source: Swift::String,
            file: Swift::String = "test.swift"
        ) -> [Diagnostic
            .Record]
        {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`optionset shell pattern`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`optionset shell pattern Tests`.Unit {
        @Test
        func `OptionSet with static let Self rawValue in body is flagged`() {
            let source = """
                struct Options: OptionSet {
                    let rawValue: Int32
                    init(rawValue: Int32) { self.rawValue = rawValue }
                    public static let create = Self(rawValue: O_CREAT)
                }
                """
            let findings = `Lint.Rule Tests`.`optionset shell pattern Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "optionset shell pattern")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `multiple platform constants in body each flagged`() {
            let source = """
                struct Options: OptionSet {
                    let rawValue: Int32
                    init(rawValue: Int32) { self.rawValue = rawValue }
                    public static let create = Self(rawValue: O_CREAT)
                    public static let truncate = Self(rawValue: O_TRUNC)
                    public static let exclusive = Self(rawValue: O_EXCL)
                }
                """
            let findings = `Lint.Rule Tests`.`optionset shell pattern Tests`.findings(in: source)
            #expect(findings.count == 3)
        }

        @Test
        func `Swift dot OptionSet conformance is recognized`() {
            let source = """
                struct Options: Swift.OptionSet {
                    let rawValue: Int32
                    init(rawValue: Int32) { self.rawValue = rawValue }
                    public static let bit = Self(rawValue: 1)
                }
                """
            let findings = `Lint.Rule Tests`.`optionset shell pattern Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`optionset shell pattern Tests`.`Edge Case` {
        @Test
        func `clean shell with only rawValue and init is NOT flagged`() {
            let source = """
                struct Options: OptionSet, Sendable {
                    let rawValue: Int32
                    init(rawValue: Int32) { self.rawValue = rawValue }
                }
                """
            let findings = `Lint.Rule Tests`.`optionset shell pattern Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `static constants in extension are NOT flagged`() {
            let source = """
                struct Options: OptionSet {
                    let rawValue: Int32
                    init(rawValue: Int32) { self.rawValue = rawValue }
                }
                extension Options {
                    public static let create = Self(rawValue: O_CREAT)
                    public static let truncate = Self(rawValue: O_TRUNC)
                }
                """
            let findings = `Lint.Rule Tests`.`optionset shell pattern Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `struct not conforming to OptionSet is NOT flagged`() {
            let source = """
                struct Holder {
                    let rawValue: Int32
                    public static let foo = Self(rawValue: 0)
                }
                """
            let findings = `Lint.Rule Tests`.`optionset shell pattern Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `static decl with the type's own name spelling is flagged too`() {
            let source = """
                struct Options: OptionSet {
                    let rawValue: Int32
                    init(rawValue: Int32) { self.rawValue = rawValue }
                    public static let none = Options(rawValue: 0)
                }
                """
            let findings = `Lint.Rule Tests`.`optionset shell pattern Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `static decl with an unrelated type's initializer is NOT flagged`() {
            let source = """
                struct Options: OptionSet {
                    let rawValue: Int32
                    init(rawValue: Int32) { self.rawValue = rawValue }
                    public static let none = Other(rawValue: 0)
                }
                """
            let findings = `Lint.Rule Tests`.`optionset shell pattern Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `dot init rawValue spelling is flagged`() {
            let source = """
                struct Options: OptionSet {
                    let rawValue: Int32
                    init(rawValue: Int32) { self.rawValue = rawValue }
                    public static let none = .init(rawValue: 0)
                }
                """
            let findings = `Lint.Rule Tests`.`optionset shell pattern Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `Self dot init rawValue spelling is flagged`() {
            let source = """
                struct Options: OptionSet {
                    let rawValue: Int32
                    init(rawValue: Int32) { self.rawValue = rawValue }
                    public static let none = Self.init(rawValue: 0)
                }
                """
            let findings = `Lint.Rule Tests`.`optionset shell pattern Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `static var (not let) with Self rawValue is flagged too`() {
            let source = """
                struct Options: OptionSet {
                    let rawValue: Int32
                    init(rawValue: Int32) { self.rawValue = rawValue }
                    public static var custom: Self = Self(rawValue: 0)
                }
                """
            let findings = `Lint.Rule Tests`.`optionset shell pattern Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `platform constant guarded by member-position if os is flagged`() {
            let source = """
                struct Options: OptionSet {
                    let rawValue: Int32
                    init(rawValue: Int32) { self.rawValue = rawValue }
                    #if os(Linux)
                    static let create = Self(rawValue: 1)
                    #endif
                }
                """
            let findings = `Lint.Rule Tests`.`optionset shell pattern Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`optionset shell pattern Tests` {
        @Test
        func `a member is flagged by each way it can make itself from a raw value`() {
            let source = """
                struct A: Sendable, OptionSet { static let a = Self(rawValue: 1) }
                struct B: Swift.OptionSet { static let a = B(rawValue: 1) }
                struct C: Kit.OptionSet { static let a = Self(rawValue: 1) }
                struct D: OptionSet { let a = Self(rawValue: 1) }
                struct E: OptionSet { public static let a = Self.init(rawValue: 1) }
                struct F: OptionSet { static let a: Self = .init(rawValue: 1) }
                struct G: OptionSet { static let a = G.init(rawValue: 1) }
                struct H: OptionSet { static let a = Kit.H.init(rawValue: 1) }
                struct I: OptionSet { static let a = Other(rawValue: 1) }
                struct J: OptionSet { static let a: J }
                struct K: OptionSet { static let a = 1 }
                struct L: OptionSet { static let a = Self(value: 1) }
                struct M: OptionSet { static let a = Self.make(rawValue: 1) }
                struct N: OptionSet { static let a = { Self }()(rawValue: 1) }
                struct O: OptionSet { static let a = Other.init(rawValue: 1); func f() {} }
                struct P { static let a = Self(rawValue: 1) }
                """
            let observation = Lint.Rule.`optionset shell pattern`.observe(Lint.Source.parsed(from: source, file: "test.swift"), .warning)
            #expect(observation.findings.map(\.location.line) == [1, 2, 5, 6, 7])
        }
    }
#endif
