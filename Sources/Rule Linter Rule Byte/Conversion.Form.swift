#if Command
    internal import Lint
    internal import Lint_Place
    internal import SwiftParser
    internal import SwiftSyntax

    extension Conversion {
        internal struct Form: Sendable {
            let pattern: ExprSyntax
            let calls: [Call]
        }

        internal static func forms(_ written: [Swift::String], _ calls: [Call]) -> [Form] {
            written.compactMap { text in
                parsed(text).statements.first?.item.as(ExprSyntax.self).map { Form(pattern: $0, calls: calls) }
            }
        }

        internal static func parsed(_ text: Swift::String) -> SourceFileSyntax {
            Parser.parse(source: text)
        }
    }

    extension Conversion.Form {
        internal static let any = "*"

        internal static func names(of form: Self, among operands: [Swift::String: Conversion.Operand]) -> [Swift::String] {
            guard let call = form.pattern.as(FunctionCallExprSyntax.self), let name = Conversion.name(of: call) else { return [] }
            if name == "[]" { return [name, "Array"] }
            if case .value? = operands[name] { return [any] }
            guard case .spelled(let types)? = operands[name] else { return [name] }
            return types.map { type in
                let parts = type.split(separator: ".").map { Swift::String($0.prefix { $0 != "<" }) }
                return parts.last ?? type
            }
        }

        internal static func matches(
            _ pattern: ExprSyntax,
            _ node: ExprSyntax,
            _ operands: [Swift::String: Conversion.Operand],
            _ found: inout [Swift::String: Syntax]
        ) -> Swift::Bool {
            if let name = pattern.as(DeclReferenceExprSyntax.self)?.baseName.text, let operand = operands[name] {
                guard Conversion.Operand.takes(operand, node) else { return false }
                found[name] = Syntax(node)
                return true
            }
            let pattern = Conversion.bare(pattern)
            let node = Conversion.bare(node)
            if let call = pattern.as(FunctionCallExprSyntax.self) {
                guard let other = node.as(FunctionCallExprSyntax.self), let given = arguments(of: other),
                    let wanted = arguments(of: call), given.map(\.label) == wanted.map(\.label),
                    matches(Conversion.callee(of: call), Conversion.callee(of: other), operands, &found)
                else { return false }
                return zip(wanted, given).allSatisfy { matches($0.value, $1.value, operands, &found) }
            }
            if let member = pattern.as(MemberAccessExprSyntax.self), let base = member.base {
                guard let other = node.as(MemberAccessExprSyntax.self), let otherBase = other.base else { return false }
                return member.declName.trimmedDescription == other.declName.trimmedDescription
                    && matches(base, otherBase, operands, &found)
            }
            if let sequence = pattern.as(SequenceExprSyntax.self) {
                guard let other = node.as(SequenceExprSyntax.self), other.elements.count == sequence.elements.count else { return false }
                return zip(sequence.elements, other.elements).allSatisfy { matches($0, $1, operands, &found) }
            }
            return Conversion.canonical(pattern) == Conversion.canonical(node)
        }

        private static func arguments(of call: FunctionCallExprSyntax) -> [(label: Swift::String?, value: ExprSyntax)]? {
            guard call.additionalTrailingClosures.isEmpty else { return nil }
            return call.arguments.map { ($0.label?.text, $0.expression) } + (call.trailingClosure.map { [(nil, ExprSyntax($0))] } ?? [])
        }
    }

    extension Conversion {
        internal static func bare(_ node: ExprSyntax) -> ExprSyntax {
            guard let tuple = node.as(TupleExprSyntax.self), tuple.elements.count == 1, let only = tuple.elements.first, only.label == nil
            else { return node }
            return bare(only.expression)
        }

        internal static func name(of call: FunctionCallExprSyntax) -> Swift::String? {
            var callee = callee(of: call)
            if let generic = callee.as(GenericSpecializationExprSyntax.self) { callee = generic.expression }
            if callee.is(ArrayExprSyntax.self) { return "[]" }
            return callee.as(MemberAccessExprSyntax.self)?.declName.baseName.text ?? callee.as(DeclReferenceExprSyntax.self)?.baseName.text
        }

        internal static func callee(of call: FunctionCallExprSyntax) -> ExprSyntax {
            guard let member = call.calledExpression.as(MemberAccessExprSyntax.self), member.declName.trimmedDescription == "init",
                let base = member.base
            else { return call.calledExpression }
            return base
        }

        internal static func canonical(_ node: some SyntaxProtocol) -> Swift::String {
            let words: Swift::Set<Swift::String> = ["some", "any", "inout", "borrowing", "consuming", "sending", "as"]
            let tokens = node.tokens(viewMode: .sourceAccurate).map { Lint.Syntax.Identifier.unescaped($0.text) }
            var text = ""
            var index = 0
            while index < tokens.count {
                let next = index + 1 < tokens.count ? tokens[index + 1] : ""
                if next == "::" || (next == "." && tokens[index] == "Swift") {
                    index += 2
                    continue
                }
                text += tokens[index] + (words.contains(tokens[index]) ? " " : "")
                index += 1
            }
            guard text.hasPrefix("Array<"), text.hasSuffix(">") else { return text }
            return "[" + text.dropFirst("Array<".count).dropLast() + "]"
        }
    }
#endif
