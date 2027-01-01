#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_SQL

    @Suite
    struct `Lint.SQL.Read Tests` {
        @Test
        func `an expression that stands alone is carried nowhere, bound to no name and in no body`() {
            let alone = DeclReferenceExprSyntax(baseName: .identifier("rows"))
            let (top, reducer) = Lint.SQL.Read.carried(ExprSyntax(alone))
            #expect(top.id == Syntax(alone).id)
            #expect(reducer == nil)
            #expect(Lint.SQL.Read.bound(Syntax(alone)) == nil)
            #expect(Lint.SQL.Read.body(around: Syntax(alone)) == nil)
        }

        @Test(arguments: [
            ("func f() { rows }", true), ("init() { rows }", true), ("var a: Int { get { rows } }", true), ("let a = { rows }", true), ("deinit { rows }", true), ("let a = rows", false),
        ])
        func `the body around an expression is a function's, an initializer's, an accessor's or a closure's`(source: Swift::String, hasBody: Swift::Bool) throws {
            let tree = Lint.Source.parsed(from: "class A { \(source) }").tree
            let rows = try #require(`Reference Finder`.references(named: "rows", after: tree.position, in: tree).first)
            #expect((Lint.SQL.Read.body(around: Syntax(rows)) != nil) == hasBody)
        }

        @Test(arguments: [
            ("a.fetch.all(db)", true), ("a.fetch.one(db)", true), ("a.fetch.count(db)", true), ("a.fetchAll(db)", true), ("a.fetchOne(db)", true), ("a.execute(db)", true),
            ("a.all(db)", false), ("a.load.all(db)", false), ("a.execute()", false), ("a.fetchCount(db)", false), ("execute(db)", false), (".execute(db)", false),
        ])
        func `a query is a call that runs a statement`(call: Swift::String, isQuery: Swift::Bool) throws {
            let node = try #require(Lint.Source.parsed(from: call).tree.statements.first?.item.as(FunctionCallExprSyntax.self))
            #expect(Lint.SQL.Read.isQuery(node) == isQuery)
        }
    }
#endif
