#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `unimplemented by hand` = Lint.Rule(.`unimplemented by hand`) { source in
            if Manifest.isUpstream(source.index.license) { return [] }
            return Lint.Syntax.collect(FunctionCallExprSyntax.self, in: source.tree, where: testingBuildsUnimplemented).map { call in
                var type = call.calledExpression.trimmedDescription
                if type.hasSuffix(".init") { type = Swift::String(type.dropLast(".init".count)) }
                let built = type.isEmpty ? ".init" : type
                return Lint.Rule.Site(
                    call,
                    here: "`\(built)` is built from closures that only report an unimplemented operation; write "
                        + "`\(built)(answering: .unimplemented)`."
                )
            }
        }
    }

    private func testingBuildsUnimplemented(_ call: FunctionCallExprSyntax) -> Swift::Bool {
        var callee = testingUnqualified(call.calledExpression.trimmedDescription)
        if callee.hasSuffix(".init") { callee = Swift::String(callee.dropLast(".init".count)) }
        guard callee.isEmpty || callee.split(separator: ".").last?.first?.isUppercase == true else { return false }
        var closures = call.arguments.compactMap { $0.expression.as(ClosureExprSyntax.self) }
        if let trailing = call.trailingClosure { closures.append(trailing) }
        closures += call.additionalTrailingClosures.map(\.closure)
        return closures.contains(where: testingOnlyReports)
    }

    private func testingOnlyReports(_ closure: ClosureExprSyntax) -> Swift::Bool {
        let statements = Swift::Array(closure.statements)
        guard let first = statements.first, statements.count <= 2, testingIsReport(first) else { return false }
        return statements.dropFirst().allSatisfy { $0.item.is(ReturnStmtSyntax.self) || $0.item.is(ThrowStmtSyntax.self) }
    }

    private func testingIsReport(_ statement: CodeBlockItemSyntax) -> Swift::Bool {
        var expression = statement.item.as(ExprSyntax.self) ?? statement.item.as(ReturnStmtSyntax.self)?.expression
        if let sequence = expression?.as(SequenceExprSyntax.self),
            sequence.elements.first?.is(DiscardAssignmentExprSyntax.self) == true
        {
            expression = sequence.elements.last
        }
        if let attempted = expression?.as(TryExprSyntax.self) { expression = attempted.expression }
        if let awaited = expression?.as(AwaitExprSyntax.self) { expression = awaited.expression }
        guard let call = expression?.as(FunctionCallExprSyntax.self) else { return false }
        return testingUnqualified(call.calledExpression.trimmedDescription) == "Interface.Unimplemented.value"
    }

    private func testingUnqualified(_ spelled: Swift::String) -> Swift::String {
        spelled.split(separator: ".", omittingEmptySubsequences: false)
            .map { component in component.split(separator: ":").suffix(1).joined() }
            .joined(separator: ".")
    }
#endif
