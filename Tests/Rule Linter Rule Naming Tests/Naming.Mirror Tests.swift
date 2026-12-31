#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite struct `Naming.Mirror Tests` {
            static let rule = Lint.Rule.`compound identifier`

            static func lines(_ source: Swift::String, _ rule: Lint.Rule) -> [Swift::String] {
                rule.observe(Lint.Source.parsed(from: source, file: "Sources/X/File.swift"), .warning).findings.map { "\($0.location.line)" }
            }

            @Test(arguments: [
                "public let openFile = Glibc.openFile", "public var openFile: Glibc.openFile", "public var openFile: Int { Darwin.openFile }",
                "public func openFile() { Glibc.openFile() }", "public func openFile(a: Musl.openFile) {}", "public func `openFile`() { Glibc.openFile() }",
            ])
            func `a declaration that mirrors the C name it uses keeps that name`(source: Swift::String) {
                #expect(Self.spans("extension A { \(source) }") == 1, "\(source)")
            }

            @Test(arguments: [
                "public func openFile() { Glibc.other() }", "public func openFile() { Other.openFile() }", "public func openFile() { make().openFile() }",
                "public func openFile()", "public func openFile() { let a: Other.openFile }", "public func openFile() { let a: [Glibc].openFile }",
            ])
            func `another name, or another module's, spares nothing`(source: Swift::String) {
                #expect(Self.spans("extension A { \(source) }") == 0, "\(source)")
            }

            static func spans(_ source: Swift::String) -> Swift::Int {
                Naming.Mirror.spans(in: Parser.parse(source: source), converter: converter).count
            }

            @Test
            func `the name is spared, what stands in the body is not`() {
                let body = "{ Glibc.openFile() }"
                #expect(Self.lines("public func openFile() \(body)", Self.rule) == ["1"])
                #expect(Self.lines("public func openFile() \(body)", Self.rule.`sparing C mirrors`).isEmpty)
                #expect(Self.lines("public func closeFile() \(body)", Self.rule.`sparing C mirrors`) == ["1"])
                func ends(_ source: Swift::String) -> [Swift::Int] {
                    Naming.Mirror.Finder.spans(in: Parser.parse(source: source)).map(\.end.utf8Offset)
                }
                #expect(ends("func a() { Glibc.a() }") == ["func a() ".utf8.count])
                #expect(ends("func a(b: Glibc.a)") == ["func a(b: Glibc.a)".utf8.count])
                #expect(ends("var a: Int { Glibc.a }") == ["var a: Int ".utf8.count])
                #expect(ends("let a = Glibc.a") == ["let a = Glibc.a".utf8.count])
            }

            @Test
            func `a type and an alias mirror a C type, what stands in the type's body does not`() {
                let rule = Lint.Rule.`compound type name`
                for kind in ["struct", "enum", "class", "actor"] {
                    #expect(Self.lines("public \(kind) FileStat { let raw: Glibc.FileStat }", rule.`sparing C mirrors`).isEmpty, "\(kind)")
                    #expect(Self.lines("public \(kind) FileStat { let raw: Int }", rule.`sparing C mirrors`) == ["1"], "\(kind)")
                    #expect(Self.lines("public \(kind) FileStat: Glibc.FileStat {\nstruct PathName {}\n}", rule.`sparing C mirrors`) == ["2"], "\(kind)")
                }
                #expect(Naming.Mirror.spans(in: Parser.parse(source: "typealias FileStat = Glibc.FileStat"), converter: Self.converter).count == 1)
                #expect(Naming.Mirror.spans(in: Parser.parse(source: "typealias FileStat = Glibc.Other"), converter: Self.converter).isEmpty)
                #expect(Naming.Mirror.spans(in: Parser.parse(source: "let a = Glibc.a, b = 1"), converter: Self.converter).isEmpty)
                #expect(Naming.Mirror.spans(in: Parser.parse(source: "let (a, b) = Glibc.a"), converter: Self.converter).isEmpty)
            }

            static var converter: SourceLocationConverter { SourceLocationConverter(fileName: "a.swift", tree: Parser.parse(source: "")) }
        }
    }
#endif
