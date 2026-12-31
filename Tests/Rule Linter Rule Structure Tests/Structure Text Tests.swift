#if Command
    import Path
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Structure

    @Suite
    struct `Structure Text Tests` {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
    }

    extension `Structure Text Tests`.Unit {
        @Test(arguments: [
            ("// TRACKING: a", "TRACKING:", " a"),
            ("a where b where c", " where ", "b where c"),
            ("ab", "ab", ""),
        ])
        func `the rest of a text starts after the first marker`(text: String, marker: String, rest: Substring) {
            #expect(structureRest(of: text, after: marker) == rest)
        }

        @Test(arguments: ["", "a", "wher e"])
        func `a text without the marker has no rest`(text: String) {
            #expect(structureRest(of: text, after: "where") == nil)
        }

        @Test
        func `empty lines go at both ends and stay between`() {
            #expect(structureTrimmedLines("\n  \na\n\n b\n\t\n") == "a\n\n b")
        }

        @Test
        func `the directory of a path ends in its last slash`() {
            #expect(structureDirectory(of: "Sources/X/A.swift") == "Sources/X/")
            #expect(structureDirectory(of: "A.swift").isEmpty)
        }

        @Test(arguments: [
            ("Swift::Array<Kit::Value>", "Swift.Array<Value>"),
            ("Kit::Outer.Inner", "Outer.Inner"),
            ("Dictionary<Swift::Int, Bool>", "Dictionary<Swift.Int, Bool>"),
        ])
        func `a type is spelled without its modules, and Swift with a dot`(type: String, spelling: String) throws {
            let tree = Parser.parse(source: "extension \(type) {}")
            let declaration = try #require(tree.statements.first?.item.as(ExtensionDeclSyntax.self))
            #expect(structureModuleSpelling(declaration.extendedType) == spelling)
        }
    }

    extension `Structure Text Tests`.`Edge Case` {
        @Test(arguments: ["", "\n", " \n\t\n"])
        func `a text of empty lines is trimmed to nothing`(text: String) {
            #expect(structureTrimmedLines(text).isEmpty)
        }
    }
#endif
