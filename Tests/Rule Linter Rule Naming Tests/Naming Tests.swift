#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite struct `Naming Tests` {
            static func functions(_ source: Swift::String) -> [FunctionDeclSyntax] {
                Parser.parse(source: source).tokens(viewMode: .sourceAccurate).compactMap { token in
                    token.text == "f" ? token.parent?.as(FunctionDeclSyntax.self) : nil
                }
            }

            static func holds(_ source: Swift::String, _ test: (FunctionDeclSyntax) -> Swift::Bool) -> Swift::Bool { functions(source).allSatisfy(test) && !functions(source).isEmpty }

            @Test
            func `a function is judged by the attributes of the type around it`() {
                func builds(_ source: Swift::String) -> Swift::Bool { Self.holds(source) { Naming.isInsideExtensionPattern(Syntax($0)) } }
                #expect(builds("@resultBuilder enum B { static func f() {} }"))
                #expect(builds("@frozen @Suite struct B { func f() {} }"))
                #expect(!builds("@frozen struct B { func f() {} }"))
                #expect(!builds("#if DEBUG\n@frozen\n#endif\nstruct B { func f() {} }"))
                #expect(!builds("extension B { func f() {} }"))
                #expect(!builds("func f() {}"))
            }

            @Test
            func `a test, a suite's member and an extension of a suite are scaffolding`() {
                func scaffolds(_ source: Swift::String) -> Swift::Bool { Self.holds(source) { Naming.isTestScaffolding(Syntax($0), attributes: $0.attributes) } }
                #expect(scaffolds("@Test func f() {}"))
                #expect(scaffolds("@Testing.Test func f() {}"))
                #expect(scaffolds("@Suite func f() {}"))
                #expect(scaffolds("@Suite struct S { struct T { func f() {} } }"))
                #expect(scaffolds("enum A { @Suite struct S {} }\nextension A.S { func f() {} }"))
                #expect(!scaffolds("@Suite struct S {}\nextension T { func f() {} }"))
                #expect(!scaffolds("@Suite struct S {}\nextension [S] { func f() {} }"))
                #expect(!scaffolds("struct S {}\nextension S { func f() {} }"))
                #expect(!scaffolds("#if DEBUG\n@Test\n#endif\nfunc f() {}"))
                #expect(!scaffolds("@MyTest func f() {}"))
            }

            @Test(arguments: [
                ("struct S: A, B.C, @unchecked D { func f() {} }", ["A", "C", "D"]), ("struct S: [Int] { func f() {} }", []), ("struct S { func f() {} }", []),
                ("extension S: A { func f() {} }", ["A"]), ("protocol P: A { func f() }", ["P"]), ("func f() {}", []),
                ("struct S: A {}\nextension S: B {}\nextension S { func f() {} }", ["A", "B"]), ("let a = 1\nstruct S: A {}\nextension S { func f() {} }", ["A"]),
                ("struct O { struct S: A {} }\nextension O.S { func f() {} }", ["A"]), ("extension O { struct S: A { struct T: B {} } }\nextension O.S.T { func f() {} }", ["B"]),
                ("struct S: A {}\nextension O.S { func f() {} }", []), ("run()\nextension S { func f() {} }", []),
            ])
            func `a member's protocols are those the file gives its type`(source: Swift::String, protocols: [Swift::String]) {
                #expect(Self.functions(source).map { Naming.conformances(Syntax($0)) } == [protocols], "\(source)")
            }

            @Test
            func `a member is private with the type around it, wherever the file declares that`() {
                func isPrivate(_ source: Swift::String) -> Swift::Bool { Self.holds(source) { Naming.hasFileprivateOrPrivateEffective(Syntax($0), modifiers: $0.modifiers) } }
                #expect(isPrivate("private func f() {}"))
                #expect(isPrivate("public static fileprivate func f() {}"))
                #expect(isPrivate("private struct S { struct T { func f() {} } }"))
                #expect(isPrivate("fileprivate extension S { func f() {} }"))
                #expect(isPrivate("private struct S {}\nextension S.T { func f() {} }"))
                #expect(!isPrivate("private struct S {}\nextension T.S { func f() {} }"))
                #expect(!isPrivate("private struct S {}\nextension [S] { func f() {} }"))
                #expect(!isPrivate("struct S { public func f() {} }"))
            }

            @Test
            func `what a type holds is told from what it computes`() {
                func stores(_ members: Swift::String) -> Swift::Bool? {
                    Parser.parse(source: "struct S { \(members) }").statements.first?.item.as(StructDeclSyntax.self).map { namingHasStoredInstanceProperty($0.memberBlock) }
                }
                #expect(stores("func f() {}; var b: Int { 1 }; let a = 1") == true)
                #expect(stores("static let a = 1; var b: Int { 1 }; func f() {}") == false)
                #expect(stores("") == false)
            }

            @Test
            func `a visitor of the syntax tree is known by its superclass`() {
                func extends(_ clause: Swift::String) -> Swift::Bool {
                    Naming.Visitor.extends(Parser.parse(source: "class C\(clause) {}").statements.first?.item.as(ClassDeclSyntax.self)?.inheritanceClause)
                }
                for name in ["SyntaxVisitor", "SyntaxAnyVisitor", "SwiftSyntax.SyntaxRewriter"] { #expect(extends(": \(name)"), "\(name)") }
                #expect(extends(": [Int], SyntaxVisitor"))
                for name in ["SyntaxProtocol", "Visitor", "SyntaxVisitor.Other", "[SyntaxVisitor]"] { #expect(!extends(": \(name)"), "\(name)") }
                #expect(!extends(""))
            }
        }
    }
#endif
