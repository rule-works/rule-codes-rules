#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `schema migration` = Lint.Rule(.`schema migration`) { source in
            if let lock = Lint.SQL.Migration.lock(beside: source), Lint.SQL.Migration.isLocked(source.path.portable, by: lock) {
                return nil
            }
            return SchemaMigrationVisitor.found(in: source.tree, isShared: Lint.SQL.Migration.isShared(source))
        }
    }

    private enum SchemaMigrationVisitor {
    }

    extension SchemaMigrationVisitor {
        static func found(in tree: some SyntaxProtocol, isShared: Swift::Bool) -> [Lint.Rule.Site] {
            var found: [Lint.Rule.Site] = []
            Lint.Syntax.walk(in: tree) { node in
                if let call = node.as(FunctionCallExprSyntax.self) {
                    let name =
                        call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
                        ?? call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text
                    if name == "execute", let argument = call.arguments.first,
                        argument.expression.is(StringLiteralExprSyntax.self)
                    {
                        found.append(Lint.Rule.Site(node, case: "string"))
                    }
                } else if let macro = node.as(MacroExpansionExprSyntax.self), macro.macroName.text == "sql" {
                    let text = macro.arguments.trimmedDescription.uppercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
                    guard text.contains("ADD COLUMN"), text.contains("NOT NULL") else { return .visitChildren }
                    let conflicts = text.contains("ON CONFLICT")
                    if text.contains("ON CONFLICT REPLACE DEFAULT") || (text.contains(" DEFAULT") && !conflicts) {
                        if conflicts == isShared {
                            found.append(Lint.Rule.Site(node, case: conflicts ? "not null column on both engines" : "not null column"))
                        }
                    } else {
                        found.append(Lint.Rule.Site(node, case: isShared ? "not null column on both engines" : "not null column"))
                    }
                }
                return .visitChildren
            }
            return found
        }
    }
#endif
