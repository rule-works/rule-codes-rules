#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Byte
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `array of utf8 view` = Lint.Rule(.`array of utf8 view`, default: .warning) { source in
            let converted = Lint.Rule.converted(in: source)
            return allocationSites(in: source) { tree in allocationUTF8Copies(tree).filter { !converted.contains($0.utf8Offset) } }
        }
    }

    private func allocationUTF8Copies(_ tree: SourceFileSyntax) -> [AbsolutePosition] {
        Lint.Syntax.collect(
            FunctionCallExprSyntax.self,
            in: tree,
            where: { node in
                guard allocationNamesArrayType(node.calledExpression),
                    node.arguments.count == 1,
                    let argument = node.arguments.first, argument.label == nil
                else { return false }
                return argument.expression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "utf8"
                    && allocationHasRepairInPlace(ExprSyntax(node))
            }
        ).map(\.positionAfterSkippingLeadingTrivia)
    }

    private func allocationHasRepairInPlace(_ array: ExprSyntax) -> Swift::Bool {
        if let member = array.parent?.as(MemberAccessExprSyntax.self) { return member.base?.id == array.id }
        return allocationIsAppended(array) || allocationIsOperand(array)
    }

    private func allocationIsAppended(_ array: ExprSyntax) -> Swift::Bool {
        guard let argument = array.parent?.as(LabeledExprSyntax.self), argument.label?.text == "contentsOf",
            let call = argument.parent?.parent?.as(FunctionCallExprSyntax.self)
        else { return false }
        return call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "append"
    }

    private func allocationIsOperand(_ array: ExprSyntax) -> Swift::Bool {
        guard let list = array.parent?.as(ExprListSyntax.self) else { return false }
        let before = list.prefix { $0.id != array.id }.last
        let after = list.drop { $0.id != array.id }.dropFirst().first
        if before?.as(BinaryOperatorExprSyntax.self)?.operator.text == "+=" { return after == nil }
        if before?.as(BinaryOperatorExprSyntax.self)?.operator.text == "==" { return allocationEndsOperand(after) }
        if after?.as(BinaryOperatorExprSyntax.self)?.operator.text == "==" { return allocationEndsOperand(before) }
        return false
    }

    private func allocationEndsOperand(_ neighbour: ExprSyntax?) -> Swift::Bool {
        guard let neighbour else { return true }
        if neighbour.is(AssignmentExprSyntax.self) || neighbour.is(UnresolvedTernaryExprSyntax.self) { return true }
        let name = neighbour.as(BinaryOperatorExprSyntax.self)?.operator.text
        return name == "&&" || name == "||"
    }
#endif
