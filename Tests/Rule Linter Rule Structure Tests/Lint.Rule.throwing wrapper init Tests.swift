#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Structure

    extension `Lint.Rule Tests` {
        @Suite
        struct `throwing wrapper init Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`throwing wrapper init Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`throwing wrapper init`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`throwing wrapper init Tests`.Unit {
        @Test
        func `throwing init with single let-binding try-only body is flagged`() {
            let source = """
                struct NonEmpty {
                    init(_ raw: [Int]) throws {
                        let base = try Base(raw)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`throwing wrapper init Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `throwing init with try-only body is flagged`() {
            let source = """
                struct NonEmpty {
                    init(_ raw: [Int]) throws {
                        try self.base = Base(raw)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`throwing wrapper init Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "throwing wrapper init")
            }
        }
    }

    extension `Lint.Rule Tests`.`throwing wrapper init Tests`.`Edge Case` {
        @Test
        func `throwing init with additional validation is NOT flagged`() {
            let source = """
                struct NonEmpty {
                    init(_ raw: [Int]) throws {
                        guard !raw.isEmpty else { throw Error.empty }
                        try self.base = Base(raw)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`throwing wrapper init Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `single-try body calling an unrelated lowercase function is NOT flagged`() {
            let source = """
                struct NonEmpty {
                    init(_ raw: [Int]) throws {
                        try validate(raw)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`throwing wrapper init Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `single-try body calling a method (not a constructor) is NOT flagged`() {
            let source = """
                struct Wrapper {
                    init(from decoder: Decoder) throws {
                        try self.load(from: decoder)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`throwing wrapper init Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `non-throwing init is NOT flagged`() {
            let source = """
                struct Wrapper {
                    init(_ raw: [Int]) {
                        self.base = raw
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`throwing wrapper init Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `extension on Int with throwing init from rule type is admitted`() {
            let source = """
                extension Int {
                    public init<Tag: ~Copyable>(_ position: Tagged<Tag, Ordinal>) throws(Ordinal.Error) {
                        self = try Int(position.underlying)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`throwing wrapper init Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `extension on module-qualified Swift dot Int with throwing init is admitted`() {
            let source = """
                extension Swift.Int {
                    public init<Tag: ~Copyable>(_ position: Tagged<Tag, Ordinal>) throws(Ordinal.Error) {
                        self = try Int(position.underlying)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`throwing wrapper init Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `extension on UInt with throwing init is admitted`() {
            let source = """
                extension UInt {
                    public init<Tag: ~Copyable>(_ position: Tagged<Tag, Cardinal>) throws(Cardinal.Error) {
                        self = try UInt(position.underlying)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`throwing wrapper init Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `throwing init on rule wrapper struct is still flagged`() {
            let source = """
                struct Wrapper {
                    init(_ raw: Int) throws {
                        self.base = try Base(raw)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`throwing wrapper init Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `throwing init delegating to its own type is not flagged`() {
            let source = """
                struct Wrapper {
                    init(_ raw: Int) throws {
                        try self.init(base: raw)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`throwing wrapper init Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`throwing wrapper init Tests`.`Edge Case` {
        static func count(_ statement: String) -> Int {
            `Lint.Rule Tests`.`throwing wrapper init Tests`.findings(
                in: "struct Wrapper { init(_ raw: Int) throws { \(statement) } }"
            ).count
        }

        @Test(arguments: [
            "try Base(raw)", "try (Base(raw))", "try Base<Int>(raw)", "try Base.init(raw)", "_ = 1 + try Base(raw)",
        ])
        func `a body that only makes the base is flagged however the call is written`(statement: String) {
            #expect(Self.count(statement) == 1)
        }

        @Test(arguments: [
            "try (Base(raw), Base(raw))", "try Base.make(raw)", "try Self(raw)", "try make()(raw)", "try base",
            "self.base = Base(raw)", "Base(raw)", "1 + 2 + Base(raw)", "",
        ])
        func `a body that does not make the base with try is not flagged`(statement: String) {
            #expect(Self.count(statement) == 0)
        }

        @Test
        func `an initializer without a body is not flagged, and one outside a named type is`() {
            #expect(`Lint.Rule Tests`.`throwing wrapper init Tests`.findings(in: "protocol P { init() throws }").isEmpty)
            for owner in ["extension [Int] { init() throws { try Base(0) } }", "init() throws { try Base(0) }"] {
                #expect(`Lint.Rule Tests`.`throwing wrapper init Tests`.findings(in: owner).count == 1, "\(owner)")
            }
        }
    }
#endif
