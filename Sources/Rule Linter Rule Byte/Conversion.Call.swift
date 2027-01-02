#if Command
    internal import Lint
    internal import Lint_Place
    internal import SwiftSyntax

    extension Conversion {
        internal struct Call: Sendable {
            let template: Swift::String
            let kinds: [Swift::String: Kind]
            let stated: Swift::String?
            let reads: Swift::Bool
        }
    }

    extension Conversion.Call {
        internal init(_ template: Swift::String, where kinds: [Swift::String: Conversion.Kind] = [:], stated: Swift::String? = nil) {
            self.init(template: template, kinds: kinds, stated: stated, reads: false)
        }

        internal init(reading template: Swift::String, where kinds: [Swift::String: Conversion.Kind]) {
            self.init(template: template, kinds: kinds, stated: nil, reads: true)
        }

        internal static func holds(_ call: Self, for operands: [Swift::String: Syntax], at node: ExprSyntax, in index: Lint.Source.Index) -> Swift::Bool {
            if let stated = call.stated, Conversion.Scope.stated(at: node) != stated { return false }
            guard call.reads || taken(by: call.template).allSatisfy({ operands[$0].map(Conversion.Scope.isOwned) ?? true }) else { return false }
            return call.kinds.allSatisfy { name, kind in
                operands[name]?.as(ExprSyntax.self).map { Conversion.Scope.holds(kind, for: $0, in: index) } == true
            }
        }

        private static func taken(by template: Swift::String) -> [Swift::String] {
            template.split(separator: "$", omittingEmptySubsequences: false).dropFirst().compactMap { part in
                let name = part.prefix(while: \.isLetter)
                return part.dropFirst(name.count).hasPrefix(".") ? nil : "$" + name
            }
        }

        internal static func written(_ call: Self, with operands: [Swift::String: Syntax]) -> Swift::String {
            let parts = call.template.split(separator: "$", omittingEmptySubsequences: false)
            return parts.dropFirst().reduce(Swift::String(parts[0])) { text, part in
                let name = part.prefix(while: \.isLetter)
                let rest = part.dropFirst(name.count)
                guard let node = operands["$" + name]?.as(ExprSyntax.self) else { return text + "$" + part }
                return text + (rest.hasPrefix(".") ? node : Conversion.bare(node)).trimmedDescription + rest
            }
        }
    }
#endif
