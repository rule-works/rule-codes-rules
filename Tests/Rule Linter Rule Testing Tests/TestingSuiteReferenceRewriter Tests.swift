#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Testing

    @Suite
    struct `TestingSuiteReferenceRewriter Tests` {
        static func rewritten(_ source: Swift::String) -> (text: Swift::String, isAmbiguous: Swift::Bool) {
            let rewriter = TestingSuiteReferenceRewriter(dissolved: [["A"], ["A", "B"]], name: "S")
            let text = rewriter.rewrite(Parser.parse(source: source)).description
            return (text, rewriter.isAmbiguous)
        }

        @Test(arguments: [
            ("A.B.make()", "`S`.make()"), ("A()", "`S`()"), ("x = .some", "x = .some"), ("C.make()", "C.make()"),
            ("let x: A.B = y", "let x: `S` = y"), ("let x: A = y", "let x: `S` = y"), ("let x: A.C = y", "let x: `S`.C = y"),
            ("let x: C.D = y", "let x: C.D = y"), ("@A struct X {}", "@A struct X {}"), ("make(  A.B.C /* a */ )", "make(  `S`.C /* a */ )"),
        ])
        func `a reference to a suite that goes becomes one to the suite that stays`(source: Swift::String, text: Swift::String) {
            let rewritten = Self.rewritten(source)
            #expect(rewritten.text == text)
            #expect(!rewritten.isAmbiguous)
        }

        @Test(arguments: ["B()", "let x: B = y"])
        func `a nested suite named alone may be another thing`(source: Swift::String) {
            let rewritten = Self.rewritten(source)
            #expect(rewritten.text == source)
            #expect(rewritten.isAmbiguous)
        }
    }
#endif
