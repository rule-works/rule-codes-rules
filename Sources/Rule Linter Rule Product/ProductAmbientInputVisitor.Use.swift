#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension ProductAmbientInputVisitor {
        enum Use {
        }
    }

    extension ProductAmbientInputVisitor.Use {
        static func isStandardDraw(_ call: FunctionCallExprSyntax) -> Swift::Bool {
            guard let base = call.calledExpression.as(MemberAccessExprSyntax.self)?.base else { return true }
            let name = base.trimmedDescription.split(separator: ".").suffix(1).joined()
            let numbers = [
                "Bool", "Int", "Int8", "Int16", "Int32", "Int64", "Int128", "UInt", "UInt8", "UInt16", "UInt32", "UInt64", "UInt128",
                "Float", "Float16", "Double", "CGFloat",
            ]
            return numbers.contains(name)
        }

        static func isOnlyText(_ value: ExprSyntax) -> Swift::Bool {
            everyUse(of: value) { use in
                let holder = use.parent?.parent?.parent
                if holder?.is(ExpressionSegmentSyntax.self) == true { return true }
                if let member = use.parent?.as(MemberAccessExprSyntax.self), member.base?.id == use.id {
                    return member.declName.baseName.text == "description"
                }
                guard let call = holder?.as(FunctionCallExprSyntax.self) else { return false }
                return ["String", "Swift.String"].contains(call.calledExpression.trimmedDescription)
            }
        }

        static func isChecked(_ value: ExprSyntax) -> Swift::Bool {
            everyUse(of: value) { use in
                isCondition(Syntax(use)) || isExpected(Syntax(use))
            }
        }

        private static func everyUse(of value: ExprSyntax, _ holds: (ExprSyntax) -> Swift::Bool) -> Swift::Bool {
            if holds(value) { return true }
            var whole = Syntax(value)
            while let parent = whole.parent, wraps(parent, whole) { whole = parent }
            guard let binding = whole.parent?.as(InitializerClauseSyntax.self)?.parent?.as(PatternBindingSyntax.self),
                let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text
            else { return false }
            let uses = Lint.Syntax.collect(DeclReferenceExprSyntax.self, in: scope(of: Syntax(binding)), where: { $0.baseName.text == name })
                .filter { $0.parent?.as(MemberAccessExprSyntax.self).map { member in member.base == nil } != true }
            return !uses.isEmpty && uses.allSatisfy { holds(named($0)) }
        }

        private static func named(_ reference: DeclReferenceExprSyntax) -> ExprSyntax {
            guard let member = reference.parent?.as(MemberAccessExprSyntax.self), member.declName.id == reference.id else {
                return ExprSyntax(reference)
            }
            return ExprSyntax(member)
        }

        private static func wraps(_ parent: Syntax, _ child: Syntax) -> Swift::Bool {
            switch parent.kind {
            case .memberAccessExpr, .tryExpr, .awaitExpr, .unsafeExpr, .forceUnwrapExpr, .optionalChainingExpr, .exprList, .sequenceExpr:
                return true

            case .functionCallExpr: return parent.as(FunctionCallExprSyntax.self)?.calledExpression.id == child.id
            case .subscriptCallExpr: return parent.as(SubscriptCallExprSyntax.self)?.calledExpression.id == child.id
            default: return false
            }
        }

        private static func scope(of node: Syntax) -> Syntax {
            var scope = node
            while let outer = scope.parent {
                scope = outer
                switch scope.kind {
                case .codeBlock, .closureExpr, .accessorBlock, .switchCase: return scope
                case .memberBlock: return scope.root
                default: continue
                }
            }
            return scope
        }

        private static func isCondition(_ node: Syntax) -> Swift::Bool {
            var current: Syntax? = node
            while true {
                guard let candidate = current, !candidate.is(CodeBlockItemSyntax.self), !candidate.is(MemberBlockItemSyntax.self) else { return false }
                if candidate.is(AttributeSyntax.self) { return true }
                if let choice = candidate.as(GuardStmtSyntax.self) {
                    return choice.body.statements.last?.item.is(ReturnStmtSyntax.self) == true
                }
                current = candidate.parent
            }
        }

        private static func isExpected(_ node: Syntax) -> Swift::Bool {
            var current = node
            while true {
                guard let parent = current.parent, !parent.is(CodeBlockItemSyntax.self), !parent.is(ClosureExprSyntax.self) else { return false }
                if let macro = parent.as(MacroExpansionExprSyntax.self) {
                    return ["expect", "require"].contains(macro.macroName.text)
                }
                if let call = parent.as(FunctionCallExprSyntax.self), call.calledExpression.id != current.as(ExprSyntax.self)?.id {
                    guard ["String", "Swift.String"].contains(call.calledExpression.trimmedDescription) else { return false }
                }
                current = parent
            }
        }
    }
#endif
