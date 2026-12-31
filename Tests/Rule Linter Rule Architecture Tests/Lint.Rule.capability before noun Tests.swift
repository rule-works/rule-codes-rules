#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Fleet
    import Testing

    @testable import Rule_Linter_Rule_Architecture

    extension `Lint.Rule Tests` {
        @Suite
        struct `capability before noun Tests` {
            static func cases(
                _ source: Swift::String,
                in repository: Fleet.Repository.Coordinate? = nil,
                file: Swift::String = "Sources/Radix/Radix.swift"
            ) -> [Swift::String] {
                Lint.Rule.`capability before noun`(in: repository).observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning)
                    .findings.map { $0.message.contains("Parser.Parser") ? "nested" : "root" }
            }

            @Test(arguments: [
                "extension Parser { public struct Radix {} }", "extension Parser { package struct Radix {} }", "extension Parser { open class Radix {} }",
                "extension `Parser` { public struct Radix {} }", "#if A\nextension Parser { public struct Radix {} }\n#endif",
                "extension Parser {\n#if A\npublic struct Radix {}\n#endif\n}", "extension Parser { struct Inner { public struct Radix {} } }",
                "extension Parser.Inner { public struct Radix {} }", "extension Cache { public actor Radix {} }",
                "print(1)\npublic func f() {}\nextension Parser { public func f() {}; public struct Radix {} }",
            ])
            func `a public type under another package's capability is found`(source: Swift::String) {
                #expect(Self.cases(source) == ["root"])
            }

            @Test(arguments: [
                "extension Parser { struct Radix {} }", "extension Parser { public struct Error {} }", "extension Radix { public struct Parser {} }",
                "public struct Parser { public struct Radix {} }", "public struct Parser {}", "extension [Int] { public struct Radix {} }",
                "#if A\npublic struct Parser {}\n#endif\nextension Parser { public struct Radix {} }", "extension Parser { public func radix() {} }",
                "#if A\n#else\nprint(1)\n#endif", "extension Radix.Parser { public struct View {} }",
            ])
            func `a type of its own, a support name and what is not public are clean`(source: Swift::String) {
                #expect(Self.cases(source).isEmpty)
            }

            @Test
            func `a capability nested directly in itself is found, whoever owns the root`() {
                #expect(Self.cases("extension Radix.Parser { public struct Parser {} }") == ["nested"])
                #expect(Self.cases("public struct Parser { public struct Parser {} }") == ["nested"])
                #expect(Self.cases("extension Radix.Parser.View { public struct Parser {} }").isEmpty)
            }

            @Test
            func `the package named for the capability may nest there, and an atom whose name begins with it`() {
                let source = "extension Parser { public struct Radix {} }"
                #expect(Self.cases(source, in: .init(name: "parser", kind: .composition)).isEmpty)
                #expect(Self.cases(source, in: .init(name: "parser-radix", kind: .atom)).isEmpty)
                #expect(Self.cases(source, in: .init(name: "parser-radix", kind: .composition)) == ["root"])
                #expect(Self.cases(source, in: .init(name: "radix-parser", kind: .atom)) == ["root"])
            }

            @Test(arguments: [
                ("Sources/Radix/Radix.swift", 1), ("Radix.swift", 0), ("Sources/Radix Test Support/Radix.swift", 0), ("Sources/Radix Macro/Radix.swift", 0),
                ("Sources/Radix Macros/Radix.swift", 0),
            ])
            func `only a target that is no macro and no test support is judged`(file: Swift::String, count: Swift::Int) {
                #expect(Self.cases("extension Parser { public struct Radix {} }", file: file).count == count)
            }
        }
    }
#endif
