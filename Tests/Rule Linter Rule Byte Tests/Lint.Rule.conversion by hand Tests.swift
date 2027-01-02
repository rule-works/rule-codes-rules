#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Byte

    extension `Lint.Rule Tests` {
        @Suite struct `conversion by hand Tests` {
            static func parsed(
                _ source: Swift::String,
                types: Swift::Set<Swift::String> = [],
                path: Lint.Source.Name = "Sources/Ledger/Ledger.swift",
                manifest: Swift::String? = nil
            ) -> Lint.Source.Parsed {
                let plain = Lint.Source.parsed(from: source, file: path, types: types)
                var index = plain.index
                index.manifest = manifest
                return Lint.Source.parsed(from: source, file: path, types: types, index: index)
            }

            static func repaired(_ source: Swift::String, beneath: Swift::Set<Swift::String> = []) -> Swift::String? {
                Conversion.repaired(parsed(source), beneath: beneath)
            }

            static func count(_ source: borrowing Lint.Source.Parsed, beneath: Swift::Set<Swift::String> = []) -> Swift::Int {
                Lint.Rule.`conversion by hand`(beneath: beneath).observe(source, .warning).findings.count
            }

            @Test func `the rule's controls hold`() {
                for outcome in Lint.Rule.`conversion by hand`.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }

            @Test func `every form of the table is read`() {
                for entry in Conversion.entries {
                    for form in entry.forms { #expect(!form.pattern.hasError && !form.calls.isEmpty, "\(entry.function): \(form.pattern)") }
                }
            }

            @Test(arguments: [
                ("\"a\".utf8.map(Byte.init(bitPattern:))", "[Byte](utf8: \"a\")"),
                ("\"a\".utf8.map(Byte.init(_:))", "[Byte](utf8: \"a\")"),
                ("\"a\".utf8.map { Byte($0) }", "[Byte](utf8: \"a\")"),
                ("\"a\".utf8.map({ (unit: UInt8) in return Byte.init(bitPattern: unit) })", "[Byte](utf8: \"a\")"),
                ("Swift.Array(\"a\".utf8).map(Byte.init(bitPattern:))", "[Byte](utf8: \"a\")"),
                ("[Byte](\"a\".utf8.lazy.map(Byte.init(bitPattern:)))", "[Byte](utf8: \"a\")"),
                ("Array<Byte>(\"a\".utf8.lazy.map(Byte.init(bitPattern:)))", "[Byte](utf8: \"a\")"),
                ("Swift::String(b).utf8.map(Byte.init(bitPattern:))", "[Byte](utf8: Swift::String(b))"),
                ("b.joined(separator: \",\").utf8.map(Byte.init(bitPattern:))", "[Byte](utf8: b.joined(separator: \",\"))"),
                ("b.name.utf8.map(Byte.init(bitPattern:))", "[Byte](bitPatterns: b.name.utf8)"),
                ("(b ?? c).utf8.map(Byte.init(bitPattern:))", "[Byte](bitPatterns: (b ?? c).utf8)"),
                ("String(decoding: b.map(\\.bitPattern), as: UTF8.self)", "String(decoding: b, as: UTF8.self)"),
                ("Swift::String(decoding: (b ?? []).lazy.map { $0.bitPattern }, as: Swift.UTF8.self)", "Swift::String(decoding: b ?? [], as: Swift.UTF8.self)"),
                ("([1, 2] as [UInt8]).map(Byte.init(bitPattern:))", "[Byte](bitPatterns: [1, 2])"),
                ("([1, b] as [Swift.UInt8]).map { Byte($0) }", "[Byte](bitPatterns: [1, b])"),
                ("[UInt8]([1, b]).map { Byte($0) }", "[Byte](bitPatterns: [1, b])"),
                ("(\"a\" + \"b\").utf8.map(Byte.init(bitPattern:))", "[Byte](utf8: \"a\" + \"b\")"),
                ("[1, b].map(Byte.init(bitPattern:))", "[Byte](bitPatterns: [1, b])"),
                ("[UInt8](b).map { Byte($0) }", "[Byte](bitPatterns: [UInt8](b))"),
                ("Cardinal(UInt(0))", "Cardinal.zero"), ("Cardinal(UInt(1))", "Cardinal.one"), ("Cardinal(UInt(0x10))", "Cardinal(0x10)"),
                ("Cardinal::Cardinal(7 as UInt)", "Cardinal::Cardinal(7)"), ("Cardinal(UInt.max)", "Cardinal.max"), ("Ordinal(UInt(1))", "Ordinal(1)"),
                ("Text.Line.Column(_unchecked: Cardinal(UInt(3)))", "Text.Line.Column(3)"),
                ("Index<B>.Count(Cardinal(1 as UInt))", "Index<B>.Count(1)"),
                ("Tagged<B, Cardinal>(Cardinal(UInt(b)))", "Tagged<B, Cardinal>(UInt(b))"),
                ("Index<[B]>.Count(_unchecked: Cardinal(UInt(b)))", "Index<[B]>.Count(UInt(b))"),
            ])
            func `a handwritten form becomes the call`(form: Swift::String, call: Swift::String) {
                #expect(Self.repaired("let a = \(form)") == "let a = \(call)")
                #expect(Self.repaired("let a = \(call)") == nil)
            }

            @Test(arguments: [
                "b?.utf8.map(Byte.init(bitPattern:))", "\"a\".utf8.lazy.map(Byte.init(bitPattern:))", "ArraySlice<Byte>(\"a\".utf8.lazy.map(Byte.init(bitPattern:)))",
                "\"a\".utf8.map { Byte(bitPattern: $0 ^ 1) }", "\"a\".utf8.map(Kit.Byte.init(bitPattern:))", "\"a\".utf16.map(Byte.init(bitPattern:))",
                "b.map(Byte.init(bitPattern:))", "[1, b].map { Byte($0) }", "[1].map { Byte(bitPattern: UInt8($0)) }", "([1] as [Int8]).map { Byte($0) }",
                "b.map(\\.bitPattern)", "String(decoding: b.map(\\.underlying), as: UTF8.self)", "String(decoding: b.map(\\.bitPattern), as: UTF16.self)",
                "JSON.String(decoding: b.map(\\.bitPattern), as: UTF8.self)", "Cardinal(UInt(b))", "Cardinal(b as UInt)", "Compass.Cardinal(UInt(1))", "Ordinal(UInt.max)",
                "Text.Line.Column(_unchecked: Cardinal(b))", "Text.Position(_unchecked: Ordinal(b))", "B(_unchecked: Cardinal(b))",
            ])
            func `what the call does not cover is passed over`(form: Swift::String) {
                #expect(Self.count(Self.parsed("let a = \(form)")) == 0)
            }

            @Test(arguments: [
                ("[Byte]", "", true), ("inout [Byte]", "", true), ("inout Swift.ArraySlice<Byte>", "", true), ("inout some RangeReplaceableCollection<Byte>", "", true),
                ("inout Buffer", "<Buffer: RangeReplaceableCollection<Byte>>", true), ("inout Buffer", "<Buffer: Sendable & RangeReplaceableCollection>", true),
                ("inout Buffer", "<Buffer: Sink>", false), ("inout Ring<Byte>", "", false),
            ])
            func `text is appended only to a collection that is known to have the function`(type: Swift::String, generic: Swift::String, known: Swift::Bool) {
                let call = "b.append(contentsOf: a.utf8.lazy.map(Byte.init(bitPattern:)))"
                func source(_ call: Swift::String) -> Swift::String { "func f\(generic)(_ a: Substring, _ b: \(type)) { \(call) }" }
                #expect(Self.repaired(source(call)) == (known ? source("b.append(utf8: a)") : nil))
            }

            @Test func `a buffer of unknown type still gets the bytes of the text from the shared function`() {
                #expect(Self.repaired("b.append(contentsOf: \"a\".utf8.map(Byte.init(bitPattern:)))") == "b.append(contentsOf: [Byte](utf8: \"a\"))")
            }

            @Test(arguments: [
                ("func f(_ a: String) { g(a.utf8.map(Byte.init(bitPattern:))) }", true), ("func f(_ a: Substring) { g(a.utf8.map(Byte.init(bitPattern:))) }", false),
                ("func f(_ a: String?) { if let a { g(a.utf8.map(Byte.init(bitPattern:))) } }", true),
                ("func f(_ a: String) { h { a in g(a.utf8.map(Byte.init(bitPattern:))) } }", false),
                ("func f(_ a: String) { for a in b { g(a.utf8.map(Byte.init(bitPattern:))) } }", false),
                ("func f() { let a = \"b\"; g(a.utf8.map(Byte.init(bitPattern:))) }", true), ("func f() { let a = b(); g(a.utf8.map(Byte.init(bitPattern:))) }", false),
                ("struct S { let a: String; func f() { g(a.utf8.map(Byte.init(bitPattern:))) } }", true),
                ("struct S { let a: Substring }\nstruct T { let a: String }\nextension S { func f() { g(a.utf8.map(Byte.init(bitPattern:))) } }", false),
                ("func f() { let a = a; g(a.utf8.map(Byte.init(bitPattern:))) }", false),
                ("struct JSON { struct String {}; func f(_ a: String) { g(a.utf8.map(Byte.init(bitPattern:))) } }", false),
            ])
            func `only text that is known to be a String is given as one`(source: Swift::String, known: Swift::Bool) {
                let call = known ? "[Byte](utf8: a)" : "[Byte](bitPatterns: a.utf8)"
                #expect(Self.repaired(source) == source.replacing("a.utf8.map(Byte.init(bitPattern:))", with: call))
            }

            @Test func `a nested type named String does not change what a literal or a qualified name is`() {
                let nested = "enum JSON { struct String {} }\n"
                for text in ["\"a\"", "Swift.String(b)"] {
                    #expect(Self.repaired(nested + "let a = \(text).utf8.map(Byte.init(bitPattern:))") == nested + "let a = [Byte](utf8: \(text))")
                }
            }

            @Test(arguments: ["borrowing", "consuming"])
            func `a parameter that cannot be given away is only read`(convention: Swift::String) {
                let text = "func f(_ a: \(convention) String) { g(a.utf8.map(Byte.init(bitPattern:))) }"
                #expect(Self.repaired(text) == "func f(_ a: \(convention) String) { g([Byte](bitPatterns: a.utf8)) }")
                let own = "extension String { \(convention) func f() { g(self.utf8.map(Byte.init(bitPattern:))) } }"
                #expect(Self.repaired(own) == "extension String { \(convention) func f() { g([Byte](bitPatterns: self.utf8)) } }")
                let added = "func f(_ a: \(convention) String, _ b: inout [Byte]) { b.append(contentsOf: a.utf8.map(Byte.init(bitPattern:))) }"
                #expect(Self.repaired(added) == "func f(_ a: \(convention) String, _ b: inout [Byte]) { b.append(utf8: a) }")
                for form in ["String(decoding: a.map(\\.bitPattern), as: UTF8.self)", "a.map(Byte.init(bitPattern:))"] {
                    #expect(Self.repaired("func f(_ a: \(convention) [UInt8]) { g(\(form)) }") == nil)
                }
                let member = "func f(_ a: \(convention) Page) { g(String(decoding: a.bytes.map(\\.bitPattern), as: UTF8.self)) }"
                #expect(Self.repaired(member) == "func f(_ a: \(convention) Page) { g(String(decoding: a.bytes, as: UTF8.self)) }")
            }

            @Test func `a literal stands alone only where the declaration states its type`() {
                #expect(Self.repaired("let a: Cardinal = Cardinal(UInt(1))") == "let a: Cardinal = 1")
                #expect(Self.repaired("func f(a: Ordinal = Ordinal(UInt(0))) {}") == "func f(a: Ordinal = 0) {}")
                #expect(Self.repaired("let a: Count = Cardinal(UInt(4))") == "let a: Count = Cardinal(4)")
            }

            @Test func `a conversion inside another is rewritten too`() {
                let source = "let a = String(decoding: (\"a\".utf8.map(Byte.init(bitPattern:))).map(\\.bitPattern), as: UTF8.self)"
                #expect(Self.repaired(source) == "let a = String(decoding: [Byte](utf8: \"a\"), as: UTF8.self)")
            }

            @Test func `a comment that the call would lose is found and left`() {
                let source = "let a = \"a\".utf8 // units\n    .map(Byte.init(bitPattern:))"
                #expect(Self.count(Self.parsed(source)) == 1)
                #expect(Self.repaired(source) == nil)
                let kept = "// before\nlet a = ([\n    1, // first\n    2,\n] as [UInt8]).map(Byte.init(bitPattern:)) // after"
                #expect(Self.repaired(kept) == "// before\nlet a = [Byte](bitPatterns: [\n    1, // first\n    2,\n]) // after")
            }

            @Test func `the owner, what lies beneath it and who does not take it are passed over`() {
                let source = "let a = \"a\".utf8.map(Byte.init(bitPattern:))\nlet b = Cardinal(UInt(2))"
                #expect(Self.count(Self.parsed(source)) == 2)
                #expect(Self.count(Self.parsed(source, types: ["Byte"])) == 1)
                #expect(Self.count(Self.parsed(source), beneath: ["byte"]) == 1)
                #expect(Self.count(Self.parsed(source, manifest: "[.package(url: \"https://github.com/rule-codes/byte.git\", branch: \"main\")]")) == 1)
                #expect(Self.count(Self.parsed(source, manifest: "[.package(path: \"../cardinal\")]")) == 1)
                #expect(Self.count(Self.parsed(source, manifest: "[]")) == 0)
            }

            @Test(arguments: [
                ("enum Compass { enum Cardinal {} }\nlet a = Cardinal(UInt(1))", 0), ("private struct Cardinal {}\nlet a = Cardinal(UInt(1))", 0),
                ("extension Compass { static let a = Cardinal(UInt(1)) }", 0), ("extension Compass.Rose { func f() { g(Cardinal(UInt(1))) } }", 0),
                ("extension Map { static let a = Cardinal(UInt(1)) }", 1), ("let a = Cardinal(UInt(1))", 1),
            ])
            func `a type of the same name is another type where it is in reach`(source: Swift::String, count: Swift::Int) {
                let package = Lint.Source.parsed(from: "enum Compass { enum Cardinal {} }").index
                #expect(Self.count(Lint.Source.parsed(from: source, file: "Sources/Ledger/Ledger.swift", index: package)) == count)
            }

            @Test func `a type that one file of the tests declares does not silence the package`() {
                let manifest = "[.package(url: \"https://github.com/rule-codes/byte\", branch: \"main\")]"
                #expect(Self.count(Self.parsed("let a = \"a\".utf8.map(Byte.init(bitPattern:))", types: ["Byte"], manifest: manifest)) == 1)
            }
        }
    }
#endif
