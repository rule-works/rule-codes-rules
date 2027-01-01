#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Testing

    @Suite
    struct `Testing Outline Tests` {
        @Test
        func `a type in a closure, an accessor or a function is no part of the outline`() {
            let source = """
                let a = { struct A { @Test func x() {} } }
                var b: Int { struct B { @Test func x() {} }; return 1 }
                func c() { struct C { @Test func x() {} } }
                struct D { @Test func x() {} }
                @Suite struct E {}
                struct F {}
                """
            let outline = `Testing Outline`(of: Parser.parse(source: source))
            #expect(outline.suites.map(\.name) == ["D", "E"])
            #expect(outline.tests.map(\.names) == [["D"]])
        }

        @Test
        func `an attribute is known by its last name, and every beginning of a path is a path`() {
            func attributes(_ source: Swift::String) -> AttributeListSyntax? {
                Parser.parse(source: source).statements.first?.item.as(FunctionDeclSyntax.self)?.attributes
            }
            #expect(attributes("#if A\n@Test\n#endif\n@available(*, deprecated) @Testing.Test func a() {}").map { testingHasAttribute($0, named: "Test") } == true)
            #expect(attributes("@Contest @available(*, deprecated) func a() {}").map { testingHasAttribute($0, named: "Test") } == false)
            #expect(testingPrefixes(["a", "b", "c"]) == [["a"], ["a", "b"], ["a", "b", "c"]])
            #expect(testingPrefixes([]).isEmpty)
        }

        @Test
        func `the parts of a written type leave its arguments and spaces out, and keep a quoted name whole`() {
            #expect(`Testing Untimed Test Visitor`.components("A . B") == ["A", "B"])
            #expect(`Testing Untimed Test Visitor`.components("A\n.B") == ["A", "B"])
            #expect(`Testing Untimed Test Visitor`.components("A<B.C<D>>.E") == ["A", "E"])
            #expect(`Testing Untimed Test Visitor`.components("`A. <B>`.C") == ["A. <B>", "C"])
            #expect(`Testing Untimed Test Visitor`.components("A>.B") == ["A", "B"])
        }
    }
#endif
