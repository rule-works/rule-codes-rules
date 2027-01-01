#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal struct `Testing Real Clock` {
        private let tree: SourceFileSyntax
        private let declared: Swift::Set<Swift::String>
        private let measures: Swift::Bool
        private let dates: Swift::Bool

        init(in tree: SourceFileSyntax) {
            self.tree = tree
            declared = Swift::Set(Lint.Syntax.collect(FunctionDeclSyntax.self, in: tree).map { Lint.Syntax.Identifier.unescaped($0.name.text) })
            measures = Lint.Syntax.contains(ImportDeclSyntax.self, in: tree, where: { $0.path.first?.name.text == "XCTest" })
            dates = !Self.declaresDate(tree)
        }
    }

    extension `Testing Real Clock` {
        private static let clocks: Swift::Set<Swift::String> = ["ContinuousClock", "SuspendingClock"]
        private static let sleeps: Swift::Set<Swift::String> = ["sleep", "usleep", "nanosleep"]
        private static let systems: Swift::Set<Swift::String> = ["Darwin", "Glibc", "Musl", "Android", "Foundation"]
        private static let foundation: Swift::Set<Swift::String> = ["Date", "Foundation.Date", "Foundation::Date"]

        func found() -> [Lint.Rule.Site] {
            var found: [Lint.Rule.Site] = []
            Lint.Syntax.walk(in: tree) { node in
                if let name = clock(node) {
                    found.append(Lint.Rule.Site(node, case: "clock", ["name": name]))
                } else if dates, let name = date(node) {
                    found.append(Lint.Rule.Site(node, case: "date", ["name": name]))
                } else if let call = node.as(FunctionCallExprSyntax.self), let name = wait(call) {
                    found.append(Lint.Rule.Site(node, case: name == "measure" ? "measure" : "sleep", ["name": name]))
                }
                return .visitChildren
            }
            guard !found.isEmpty else { return [] }
            return found.filter { site in tree.token(at: site.position).map { `Testing Unchecked Test Visitor`.linksIssue(around: Syntax($0)) } != true }
        }

        private func clock(_ node: Syntax) -> Swift::String? {
            if let member = node.as(MemberAccessExprSyntax.self), member.declName.baseName.text == "now", let base = member.base,
                Self.last(of: base) == "DispatchTime"
            {
                return "DispatchTime.now"
            }
            let name = node.as(DeclReferenceExprSyntax.self)?.baseName ?? node.as(IdentifierTypeSyntax.self)?.name ?? node.as(MemberTypeSyntax.self)?.name
            return [name?.text].compactMap(\.self).first(where: Self.clocks.contains)
        }

        private func date(_ node: Syntax) -> Swift::String? {
            if let member = node.as(MemberAccessExprSyntax.self) {
                guard member.declName.baseName.text == "now", let base = member.base else { return nil }
                return Self.foundation.contains(base.trimmedDescription) ? "Date.now" : nil
            }
            guard let call = node.as(FunctionCallExprSyntax.self), call.arguments.isEmpty, call.trailingClosure == nil else { return nil }
            return Self.foundation.contains(call.calledExpression.trimmedDescription) ? "Date()" : nil
        }

        private static func declaresDate(_ tree: SourceFileSyntax) -> Swift::Bool {
            Lint.Syntax.contains(
                Syntax.self,
                in: tree,
                where: { node in
                    let name = Lint.Scope.Declaration.nominal(node)?.name ?? node.as(TypeAliasDeclSyntax.self)?.name
                    return name?.text == "Date"
                }
            )
        }

        private func wait(_ call: FunctionCallExprSyntax) -> Swift::String? {
            if let member = call.calledExpression.as(MemberAccessExprSyntax.self) {
                let name = member.declName.baseName.text
                guard let base = member.base.flatMap(Self.last) else { return nil }
                if name == "sleep", ["Task", "Thread"].contains(base) { return Self.hands(call) ? nil : "\(base).sleep" }
                if Self.sleeps.contains(name), Self.systems.contains(base) { return Self.hands(call) ? nil : name }
                return name == "measure" && base == "self" && measures ? name : nil
            }
            guard let name = call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text, !declared.contains(name) else { return nil }
            if Self.sleeps.contains(name) { return Self.hands(call) ? nil : name }
            return name == "measure" && measures ? name : nil
        }

        private static func hands(_ call: FunctionCallExprSyntax) -> Swift::Bool {
            call.trailingClosure != nil || call.arguments.contains { $0.label?.text == "by" }
        }

        private static func last(of expression: ExprSyntax) -> Swift::String? {
            if let member = expression.as(MemberAccessExprSyntax.self) { return member.declName.baseName.text }
            if let generic = expression.as(GenericSpecializationExprSyntax.self) { return last(of: generic.expression) }
            return expression.as(DeclReferenceExprSyntax.self)?.baseName.text
        }
    }
#endif
