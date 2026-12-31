#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite struct `Lint.Word Tests` {
            @Test
            func `a source is the text behind the marker of the first comment that has one`() {
                #expect(Lint.Word.source(in: [.lineComment("// SOURCE: RFC 9110, 5.1  "), .newlines(1)]) == "RFC 9110, 5.1")
                #expect(Lint.Word.source(in: [.docLineComment("///SOURCE:A"), .newlines(1)]) == "A")
                #expect(Lint.Word.source(in: [.lineComment("// Other."), .spaces(1), .lineComment("// SOURCE: A"), .lineComment("// SOURCE: B")]) == "A")
                #expect(Lint.Word.source(in: [.lineComment("// SOURCE:")])?.isEmpty == true)
                #expect(Lint.Word.source(in: [.lineComment("// source: A"), .blockComment("/* SOURCE: A */")]) == nil)
                #expect(Lint.Word.source(in: []) == nil)
            }
        }
    }
#endif
