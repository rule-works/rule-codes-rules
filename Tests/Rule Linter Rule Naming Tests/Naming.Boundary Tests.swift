#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite struct `Naming.Boundary Tests` {
            static func spared(_ body: Swift::String) -> [Swift::String] {
                let source = "func f(count: Int, of size: Int) { \(body) }\n"
                let tree = Parser.parse(source: source)
                return Naming.Boundary.Finder.tokens(in: tree).map(\.text)
            }

            @Test
            func `what a C function takes spares the raw value and the parameter it is made of`() {
                #expect(Self.spared("Glibc.read(count)") == ["count"])
                #expect(Self.spared("Glibc.read(size)") == ["of"])
                #expect(Self.spared("Glibc.read(other)") == [])
                #expect(Self.spared("Glibc.read(file.rawValue, 1)") == ["rawValue"])
                #expect(Self.spared("Glibc.read(file.other)") == [])
                #expect(Self.spared("Glibc.read(.rawValue)") == [])
                #expect(Self.spared("Other.read(count)") == [])
                #expect(Self.spared("read(count)") == [])
                #expect(Self.spared("make().read(count)") == [])
            }

            @Test
            func `a conversion on the way does not hide it`() {
                for wrapped in [
                    "(count)", "unsafe count", "Int32(count)", "Int32(truncatingIfNeeded: count)", "size_t(count)", "Module.size_t(count)", "Pointer<Int>(count)", "Swift.Int32((count))",
                ] {
                    #expect(Self.spared("Glibc.read(\(wrapped))") == ["count"], "\(wrapped)")
                }
                for wrapped in ["(count, 1)", "convert(count)", "Int32(other: count)", "Int32(count, 1)", "Int32(count) { }", "file.convert(count)", "_t(count)", "make()(count)", ".Int32(count)"] {
                    #expect(Self.spared("Glibc.read(\(wrapped))") == [], "\(wrapped)")
                }
                #expect(Self.spared("Glibc.read(file.rawValue.assumingMemoryBound(to: Int.self))") == ["rawValue", "assumingMemoryBound"])
                #expect(Self.spared("Glibc.read(file.rawValue.assumingMemoryBound(of: Int.self))") == [])
                #expect(Self.spared("Glibc.read(file.rawValue.other(to: Int.self))") == [])
            }

            @Test
            func `outside a function there is no parameter`() {
                #expect(Naming.Boundary.Finder.tokens(in: Parser.parse(source: "let a = Glibc.read(count)")).isEmpty)
                #expect(Naming.Boundary.Finder.tokens(in: Parser.parse(source: "let a = { Glibc.read(count) }")).isEmpty)
            }

            @Test
            func `the rule spares the parameter, and only it`() {
                func lines(_ rule: Lint.Rule) -> [Swift::String] {
                    let source = "public func f(\n  count: Int,\n  size: Int\n) { Glibc.read(count) }\n"
                    return rule.observe(Lint.Source.parsed(from: source, file: "Sources/X/File.swift"), .warning).findings.map { "\($0.location.line)" }
                }
                #expect(lines(.`int public parameter`) == ["2", "3"])
                #expect(lines(Lint.Rule.`int public parameter`.`sparing C arguments`) == ["3"])
            }
        }
    }
#endif
