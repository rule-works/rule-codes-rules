#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `fetch call` = Lint.Rule(.`fetch call`) { source in
            `Fetch Call Visitor`.names(in: source.tree).map { Site($0) }
        }
    }

    internal enum `Fetch Call Visitor` {}

    extension `Fetch Call Visitor` {
        static func names(in tree: SourceFileSyntax) -> [TokenSyntax] {
            Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree).compactMap { node in
                guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
                    ["fetchAll", "fetchOne", "fetchCount"].contains(member.declName.baseName.text)
                else { return nil }
                return member.declName.baseName
            }
        }
    }
#endif
