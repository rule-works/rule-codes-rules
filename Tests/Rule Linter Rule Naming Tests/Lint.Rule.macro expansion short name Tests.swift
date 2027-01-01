#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite
        struct `macro expansion short name Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`macro expansion short name Tests` {
        static func message(_ name: Swift::String) -> Swift::String {
            "[macro expansion short name]: macro-generated source refers to the type `\(name)` by a "
                + "short or unqualified name; spell the full type name."
        }

        static func findings(in source: Swift::String) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: "Sources/Value Macros/ValueMacro.swift")
            return Lint.Rule.`macro expansion short name`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`macro expansion short name Tests`.Unit {
        @Test
        func `unqualified extension target is flagged`() {
            let source = """
                struct ValueMacro: ExtensionMacro {
                    static func expansion() -> [ExtensionDeclSyntax] {
                        ["extension Value: Swift.Sendable {}"]
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source)
            let count = findings.count
            #expect(count == 1)
            if count == 1 {
                #expect(findings[0].identifier == "macro expansion short name")
                #expect(findings[0].severity == .warning)
                #expect(findings[0].message == `Lint.Rule Tests`.`macro expansion short name Tests`.message("Value"))
            }
        }
    }

    extension `Lint.Rule Tests`.`macro expansion short name Tests`.`Edge Case` {
        @Test
        func `escape sequences are text, not type names`() {
            let source = #"""
                struct ValueMacro: MemberMacro {
                    static func expansion() -> [DeclSyntax] {
                        let members = ["a", "b"].joined(separator: "\n\n    ")
                        let tab = "\t\u{20}\\"
                        return []
                    }
                }
                """#
            let findings = `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `adjacent interpolations are not a type name`() {
            let source = #"""
                struct ValueMacro: ExtensionMacro {
                    static func expansion() -> [ExtensionDeclSyntax] {
                        ["extension \(type.trimmed)\(raw: conformance) {}"]
                    }
                }
                """#
            let findings = `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a short name repeated in one literal is one finding`() {
            let source = """
                struct ValueMacro: ExtensionMacro {
                    static func expansion() -> [ExtensionDeclSyntax] {
                        ["extension Value: Sendable {} extension Other: Sendable {}"]
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source)
            #expect(findings.map(\.message).count == Swift::Set(findings.map(\.message)).count)
            #expect(findings.contains { $0.message == `Lint.Rule Tests`.`macro expansion short name Tests`.message("Sendable") })
        }

        @Test
        func `fully qualified extension target and inherited type are lawful`() {
            let source = """
                struct ValueMacro: ExtensionMacro {
                    static func expansion() -> [ExtensionDeclSyntax] {
                        ["extension Domain.Value: Swift.Sendable {}"]
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `fully qualified target with unqualified inherited type still fires`() {
            let source = """
                struct ValueMacro: ExtensionMacro {
                    static func expansion() -> [ExtensionDeclSyntax] {
                        ["extension Domain.Value: Sendable {}"]
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source)
            let count = findings.count
            #expect(count == 1)
            if count == 1 {
                #expect(findings[0].message == `Lint.Rule Tests`.`macro expansion short name Tests`.message("Sendable"))
            }
        }

        @Test
        func `an alias declared in another literal of the expansion is lawful`() {
            let source = #"""
                struct ValueMacro: PeerMacro {
                    static func expansion() -> [DeclSyntax] {
                        var members: [String] = []
                        members.append("\(access)typealias Value = \(type)")
                        members.append("\(access)static var testValue: Value { \(value) }")
                        members.append("static var other: Other { \(value) }")
                        return []
                    }
                }
                """#
            let findings = `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source)
            #expect(findings.map(\.message) == [`Lint.Rule Tests`.`macro expansion short name Tests`.message("Other")])
        }

        @Test
        func `non macro expansion function is out of scope`() {
            let source = """
                struct Builder {
                    static func expansion() -> Swift.String {
                        "extension Value: Swift.Sendable {}"
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`macro expansion short name Tests`.`Edge Case` {
        @Test(arguments: [
            "@storageRestrictions(initializes: _value) init(initialValue) { _value = initialValue }",
            "@inlinable @usableFromInline func value() {}",
            "@available(*, deprecated) @discardableResult @_spi(Internal) func value() {}",
        ])
        func `a compiler-defined attribute is not a short type name`(generated: Swift::String) {
            let source = """
                struct ValueMacro: AccessorMacro {
                    static func expansion() -> [AccessorDeclSyntax] {
                        ["\(generated)"]
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source)
            #expect(findings.isEmpty, "\(generated)")
        }

        @Test
        func `an unqualified property wrapper attribute still fires`() {
            let source = """
                struct ValueMacro: MemberMacro {
                    static func expansion() -> [DeclSyntax] {
                        ["@Wrapper var x = 0"]
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source)
            #expect(findings.map(\.message) == [`Lint.Rule Tests`.`macro expansion short name Tests`.message("Wrapper")])
        }
    }

    extension `Lint.Rule Tests`.`macro expansion short name Tests`.Unit {
        static func names(_ body: Swift::String) -> [Swift::String] {
            let source = "struct ValueMacro: MemberMacro {\n    static func expansion() -> [DeclSyntax] {\n\(body)\n    }\n}"
            typealias Tests = `Lint.Rule Tests`.`macro expansion short name Tests`
            return Tests.findings(in: source).map(\.message).compactMap { message in
                ["Value", "Other", "Third"].first { Tests.message($0) == message }
            }
        }

        @Test(arguments: [
            #"throw "extension Value {}""#, #"note(message: "extension Value {}")"#, #"ValueMessage("extension Value {}")"#,
            #"Value.Diagnostic("extension Value {}")"#, #"fail(Value.syntaxError("extension Value {}"))"#,
            #"func help() { emit("extension Value {}") }"#,
        ])
        func `the text of a message and of a helper is no generated source`(body: Swift::String) {
            #expect(Self.names(body).isEmpty)
        }

        @Test(arguments: [
            #"emit("extension Value {}")"#, #"emit(source: "extension Value {}")"#, #"Value.emit("extension Value {}")"#,
            #"emitters[0]("extension Value {}")"#, #"ValueError(); emit("extension Value {}")"#,
        ])
        func `the text of any other call is generated source`(body: Swift::String) {
            #expect(Self.names(body) == ["Value"])
        }

        @Test(arguments: [
            (#"emit("let a: \u{56}alue")"#, ["Value"]),
            (#"emit("let a:\tValue\nlet b:\rOther\nlet c:\0Third")"#, ["Value", "Other", "Third"]),
            (#"emit("let a = \"Text\"; let b: Value")"#, ["Value"]),
            (#"emit("let a = \"\'\"; let b: Value")"#, ["Value"]),
            (#"emit("let a = \"\\nText\"\nlet b: Value")"#, ["Value"]),
            (#"emit("let a: \qValue")"#, ["Value"]),
            (##"emit(#"let a = "\n"; let b:\#nValue"#)"##, ["Value"]),
            (##"emit(#"let a = "\#\nText"\#nlet b: Value"#)"##, ["Value"]),
        ])
        func `an escape in generated source stands for its character`(body: Swift::String, names: [Swift::String]) {
            #expect(Self.names(body) == names)
        }

        @Test(arguments: [
            #"emit("let a: \uValue")"#, #"emit("let a: \u{Other}Value")"#, #"emit("let a: \u{D800}Value")"#, #"emit("let a: \u{56Value")"#, #"emit("let a: \u56}Value")"#,
        ])
        func `an escape that gives no character stays in the source, which then names no type there`(body: Swift::String) {
            #expect(Self.names(body).isEmpty)
        }

        @Test func `a type named in two literals is a finding in each, and an alias of either is none`() {
            #expect(Self.names("emit(\"let a: Value\")\nemit(\"let b: Value\")") == ["Value", "Value"])
            #expect(Self.names("emit(\"typealias Value = Swift.Int\")\nemit(\"let b: Value\")").isEmpty)
            #expect(Self.names("emit(\"typealias  Value=Swift.Int; let a: Other\")\nemit(\"let b: Value\")") == ["Other"])
            #expect(Self.names("emit(\"struct Row<Value> { let typealiasValue: Other }\")") == ["Other"])
        }

        @Test func `text around an interpolation is one source`() {
            #expect(Self.names(#"emit("let a: \(name)Value")"#).isEmpty)
            #expect(Self.names(#"emit("let a: \(name)\(name); let b: Value; let c: \(name)")"#) == ["Value"])
        }
    }

    extension `Lint.Rule Tests`.`macro expansion short name Tests`.`Edge Case` {
        @Test
        func `only the expansion of a type that is a macro is read`() {
            func count(_ source: Swift::String) -> Swift::Int { `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source).count }
            let body = #"{ ["extension Domain.A: Sendable {}"] }"#
            #expect(count("struct M: MemberMacro { static func expansion() -> [DeclSyntax] \(body) }") == 1)
            #expect(count("class M: SwiftSyntaxMacros.MemberMacro { class func expansion() -> [DeclSyntax] \(body) }") == 1)
            #expect(count("struct M: Sendable, MemberMacro { static func expansion() -> [DeclSyntax] \(body) }") == 1)
            #expect(count("struct M: Sendable, [Int] { static func expansion() -> [DeclSyntax] \(body) }") == 0)
            #expect(count("struct M { static func expansion() -> [DeclSyntax] \(body) }") == 0)
            #expect(count("struct M: MemberMacro { func expansion() -> [DeclSyntax] \(body) }") == 0)
            #expect(count("struct M: MemberMacro { static func other() -> [DeclSyntax] \(body) }") == 0)
            #expect(count("static func expansion() -> [DeclSyntax] \(body)") == 0)
        }

        @Test
        func `a type is short unless it is a parameter, stands in a module or holds a member`() {
            func names(_ source: Swift::String) -> [Swift::String] { `Naming Macro Expansion Short Name Type Finder`.names(in: Parser.parse(source: source)) }
            #expect(names("func f<T>(a: T, b: U) {}") == ["U"])
            #expect(names("let a: Swift::Int; let b: Swift.Int; let c: Int") == ["Int"])
            #expect(names("let a: Self; let b: [__macro_interpolation__]") == [])
            #expect(names("@inlinable @Lowercase func f() {}") == ["Lowercase"])
            #expect(names("let a: Array<Int>.Index") == ["Int"])
        }
    }
#endif
