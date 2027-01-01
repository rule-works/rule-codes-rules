#if Command
    internal import SwiftSyntax

    internal enum `Platform Embedded Condition` {}

    extension `Platform Embedded Condition` {
        static func excludes(_ node: Syntax) -> Swift::Bool {
            var current = node
            while let parent = current.parent {
                if let clause = current.as(IfConfigClauseSyntax.self), let list = parent.as(IfConfigClauseListSyntax.self),
                    isLeftOut(clause, of: list)
                {
                    return true
                }
                if let attributed = current.asProtocol((any WithAttributesSyntax).self), isUnavailable(attributed.attributes) {
                    return true
                }
                current = parent
            }
            return false
        }

        private static func isLeftOut(_ clause: IfConfigClauseSyntax, of list: IfConfigClauseListSyntax) -> Swift::Bool {
            for earlier in list {
                if earlier.id == clause.id { break }
                if earlier.condition.flatMap(value) == true { return true }
            }
            return clause.condition.flatMap(value) == false
        }

        private static func isUnavailable(_ attributes: AttributeListSyntax) -> Swift::Bool {
            attributes.contains { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "_unavailableInEmbedded" }
        }

        private static func value(_ condition: ExprSyntax) -> Swift::Bool? {
            if let call = condition.as(FunctionCallExprSyntax.self) {
                let isEmbedded =
                    call.calledExpression.trimmedDescription == "hasFeature"
                    && call.arguments.first?.expression.trimmedDescription == "Embedded"
                return isEmbedded ? true : nil
            }
            if let negation = condition.as(PrefixOperatorExprSyntax.self), negation.operator.text == "!" {
                return value(negation.expression).map { !$0 }
            }
            if let parenthesized = condition.as(TupleExprSyntax.self), parenthesized.elements.count == 1 {
                return parenthesized.elements.first.flatMap { value($0.expression) }
            }
            guard let sequence = condition.as(SequenceExprSyntax.self) else { return nil }
            var alternatives: [[Swift::Bool?]] = []
            var terms: [Swift::Bool?] = []
            for element in sequence.elements {
                guard let joined = element.as(BinaryOperatorExprSyntax.self) else {
                    terms.append(value(element))
                    continue
                }
                if joined.operator.text == "||" {
                    alternatives.append(terms)
                    terms = []
                }
            }
            alternatives.append(terms)
            let each = alternatives.map { terms -> Swift::Bool? in
                if terms.contains(false) { return false }
                return terms.allSatisfy { $0 == true } ? true : nil
            }
            if each.contains(true) { return true }
            return each.allSatisfy { $0 == false } ? false : nil
        }
    }
#endif
