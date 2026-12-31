#if Command
    import Lint
    import SwiftParser
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    @Suite
    struct `Manifest.Facts Tests` {
        static func facts(_ source: Swift::String) -> Manifest.Facts {
            Manifest.Facts(tree: Parser.parse(source: source))
        }

        @Test(arguments: [
            "", "import Kit", "public enum Kit {}", "extension Kit { enum Part {} }", "#if DEBUG\nimport Kit\n#endif",
            "extension Kit {\n#if DEBUG\nenum Part {}\n#endif\n}", "#if DEBUG\n#endif",
        ])
        func `a file of imports and bare namespaces is empty`(source: Swift::String) {
            #expect(Self.facts(source).empty, "\(source)")
        }

        @Test(arguments: [
            "print(1)", "struct Kit {}", "enum Kit { case one }", "enum Kit: Error {}", "enum Kit<Value> {}", "extension Kit: Error {}",
            "typealias Kit = Int", "func kit() {}", "@freestanding(expression) macro kit() = #externalMacro(module: \"A\", type: \"B\")",
            "#if DEBUG\nstruct Kit {}\n#endif", "extension Kit {\n#if DEBUG\nstruct Part {}\n#endif\n}", "extension Kit { func part() {} }",
            "struct Outer {\n#if DEBUG\n@frozen\n#endif\nstruct Kit {}\n}",
        ])
        func `a file that declares anything else is not empty`(source: Swift::String) {
            #expect(!Self.facts(source).empty, "\(source)")
        }

        @Test
        func `each type, alias and macro is recorded with its path, kind and access`() {
            let declarations = Self.facts(
                """
                public enum Kit { struct Part {}; open class Base {} }
                public extension Kit { struct Shown {}; private struct Hidden {}; typealias Name = Int }
                extension `Kit`.Part { public actor Worker {} }
                @freestanding(expression) public macro sum() = #externalMacro(module: "A", type: "B")
                """
            ).declarations
            #expect(
                declarations.map(\.path) == [
                    ["Kit"], ["Kit", "Part"], ["Kit", "Base"], ["Kit", "Shown"], ["Kit", "Hidden"], ["Kit", "Name"], ["Kit", "Part", "Worker"], ["sum"],
                ]
            )
            #expect(declarations.map(\.kind) == [.type, .type, .type, .type, .type, .alias, .type, .macro])
            #expect(declarations.map(\.isPublic) == [true, false, true, true, false, true, true, true])
        }

        @Test
        func `a declaration's key holds its requirements and the conditions it is compiled under`() {
            let declarations = Self.facts(
                """
                #if os(Linux)
                    extension Kit where Value:   Equatable { enum Part {} }
                #elseif DEBUG
                    enum Second {}
                #else
                    enum Third {}
                #endif
                """
            ).declarations
            #expect(
                declarations.map(\.key) == [
                    "Kit.Part where Value: Equatable if os(Linux)", "Second where  if !(os(Linux)) && DEBUG", "Third where  if !(os(Linux)) && !(DEBUG)",
                ]
            )
        }

        @Test
        func `the path of a written type leaves its arguments out, an arrow in them too`() {
            #expect(manifestTypePath("Kit.Part") == ["Kit", "Part"])
            #expect(manifestTypePath("`Kit` . Part") == ["Kit", "Part"])
            #expect(manifestTypePath("Kit<Array<Int>>.Part") == ["Kit", "Part"])
            #expect(manifestTypePath("Kit<() -> Int>.Part") == ["Kit", "Part"])
            #expect(manifestTypePath("Kit>.Part") == ["Kit", "Part"])
        }
    }
#endif
