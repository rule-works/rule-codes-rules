#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum `Platform Key Path Function` {}

    extension `Platform Key Path Function` {
        private static let unlabelled: Swift::Set<Swift::String> = [
            "map", "compactMap", "flatMap", "filter", "forEach", "mapValues", "compactMapValues", "allSatisfy",
        ]

        private static let labelled: [Swift::String: Swift::Set<Swift::String>] = [
            "where": ["contains", "first", "last", "firstIndex", "lastIndex", "removeAll", "count"],
            "while": ["drop", "prefix"],
            "by": ["partition"],
            "whereSeparator": ["split"],
        ]

        static func found(in tree: SourceFileSyntax) -> [Found] {
            var found: [Found] = []
            Lint.Syntax.walk(in: tree) { syntax in
                if let node = syntax.as(KeyPathExprSyntax.self), isFunction(node),
                    !`Platform Embedded Condition`.excludes(Syntax(node))
                {
                    found.append(.init(node: node, closure: closure(of: node)))
                }
                return .visitChildren
            }
            return found
        }

        static func repaired(_ tree: SourceFileSyntax, found: [Found]) -> Swift::String? {
            var bytes = Swift::Array(tree.description.utf8)
            for each in found.reversed() {
                guard let closure = each.closure else { return nil }
                let start = each.node.positionAfterSkippingLeadingTrivia.utf8Offset
                let end = each.node.endPositionBeforeTrailingTrivia.utf8Offset
                bytes.replaceSubrange(start..<end, with: closure.utf8)
            }
            return Swift::String(decoding: bytes, as: Swift::UTF8.self)
        }

        private static func isFunction(_ node: KeyPathExprSyntax) -> Swift::Bool {
            if let argument = node.parent?.as(LabeledExprSyntax.self) {
                return isArgumentOfFunctionType(argument)
            }
            guard let initializer = node.parent?.as(InitializerClauseSyntax.self),
                let binding = initializer.parent?.as(PatternBindingSyntax.self),
                var type = binding.typeAnnotation?.type
            else { return false }
            if let attributed = type.as(AttributedTypeSyntax.self) { type = attributed.baseType }
            return type.is(FunctionTypeSyntax.self)
        }

        private static func isArgumentOfFunctionType(_ argument: LabeledExprSyntax) -> Swift::Bool {
            guard let list = argument.parent?.as(LabeledExprListSyntax.self),
                let call = list.parent?.as(FunctionCallExprSyntax.self),
                let name = name(of: call.calledExpression)
            else { return false }
            let label = argument.label?.text
            if name == "Dictionary" {
                return label == "by" && list.first?.label?.text == "grouping"
            }
            guard list.count == 1 else { return false }
            guard let label else { return unlabelled.contains(name) }
            return labelled[label]?.contains(name) == true
        }

        private static func name(of callee: ExprSyntax) -> Swift::String? {
            if let member = callee.as(MemberAccessExprSyntax.self) { return member.declName.baseName.text }
            return callee.as(DeclReferenceExprSyntax.self)?.baseName.text
        }

        private static func closure(of node: KeyPathExprSyntax) -> Swift::String? {
            var body = "$0"
            for component in node.components {
                switch component.component {
                case .property(let property):
                    if property.declName.baseName.tokenKind == .keyword(.self) { continue }
                    body += "." + property.trimmedDescription

                case .subscript(let `subscript`):
                    let stated = `subscript`.trimmedDescription
                    guard !stated.contains("$") else { return nil }
                    body += stated

                default:
                    body += component.component.trimmedDescription
                }
            }
            return "{ " + body + " }"
        }
    }
#endif
