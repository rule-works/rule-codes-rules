#if Command
    internal import Lint
    internal import Lint_Place
    internal import SwiftSyntax

    internal struct Conversion: Sendable {
        let function: Swift::String
        let package: Swift::String
        let type: Swift::String
        let operands: [Swift::String: Operand]
        let forms: [Form]
    }

    extension Conversion {
        internal static func found(
            in source: borrowing Lint.Source.Parsed,
            tree: SourceFileSyntax? = nil,
            beneath: Swift::Set<Swift::String> = []
        ) -> [Found] {
            let open = Swift::Set(entries.indices.filter { !beneath.contains(entries[$0].package) })
            guard !open.isEmpty else { return [] }
            var found: [Found] = []
            var pending = [Syntax(tree ?? source.tree)]
            while let node = pending.popLast() {
                if let call = node.as(FunctionCallExprSyntax.self), let match = match(ExprSyntax(call), among: open, in: source.index) {
                    found.append(match)
                    pending.append(contentsOf: match.operands.values.sorted { $1.position < $0.position })
                } else {
                    pending.append(contentsOf: node.children(viewMode: .sourceAccurate).reversed())
                }
            }
            guard !found.isEmpty else { return [] }
            guard let taken = Manifest.packages(takenBy: source) else {
                return found.filter { !Lint.Brand.owned([$0.conversion.type], in: source) }
            }
            return found.filter { taken.contains($0.conversion.package) }
        }

        private static func match(_ node: ExprSyntax, among open: Swift::Set<Swift::Int>, in index: Lint.Source.Index) -> Found? {
            guard let name = node.as(FunctionCallExprSyntax.self).flatMap(name(of:)) else { return nil }
            for (number, form) in named[name] ?? [] where open.contains(number) {
                let entry = entries[number]
                var operands: [Swift::String: Syntax] = [:]
                guard Form.matches(form.pattern, node, entry.operands, &operands), !Scope.shadows(entry.type, at: node, in: index),
                    let call = form.calls.first(where: { Call.holds($0, for: operands, at: node, in: index) })
                else { continue }
                return Found(conversion: entry, node: node, operands: operands, call: Call.written(call, with: operands))
            }
            return nil
        }

        private static let named: [Swift::String: [(number: Swift::Int, form: Form)]] = entries.enumerated().reduce(into: [:]) { named, entry in
            for form in entry.element.forms {
                for name in Swift::Set(Form.names(of: form, among: entry.element.operands)) { named[name, default: []].append((entry.offset, form)) }
            }
        }
    }

    extension Conversion {
        internal static func repaired(_ source: borrowing Lint.Source.Parsed, beneath: Swift::Set<Swift::String>) -> Swift::String? {
            var tree = source.tree
            var contents: Swift::String?
            for _ in 0..<8 {
                let found = found(in: source, tree: tree, beneath: beneath).filter { !Found.dropsComment($0) }
                guard !found.isEmpty else { break }
                let written = rewritten(tree, found)
                contents = written
                tree = parsed(written)
            }
            return contents
        }

        private static func rewritten(_ tree: SourceFileSyntax, _ found: [Found]) -> Swift::String {
            var text = Swift::Array(tree.description.utf8)
            let outer = found.reduce(into: [] as [Found]) { outer, each in
                if outer.last.map({ $0.node.endPosition <= each.node.position }) ?? true { outer.append(each) }
            }
            for each in outer.reversed() {
                let start = each.node.positionAfterSkippingLeadingTrivia.utf8Offset
                let end = each.node.endPositionBeforeTrailingTrivia.utf8Offset
                text.replaceSubrange(start..<end, with: each.call.utf8)
            }
            return Swift::String(decoding: text, as: Swift::UTF8.self)
        }

        internal static func converted(by found: [Found]) -> Swift::Set<Swift::Int> {
            var offsets: Swift::Set<Swift::Int> = []
            for each in found {
                offsets.formUnion(starts(in: each.node))
                for (name, operand) in each.operands {
                    if case .value? = each.conversion.operands[name] { offsets.subtract(starts(in: operand)) }
                }
            }
            return offsets
        }

        private static func starts(in node: some SyntaxProtocol) -> [Swift::Int] {
            node.tokens(viewMode: .sourceAccurate).map(\.positionAfterSkippingLeadingTrivia.utf8Offset)
        }

        internal static func oneLine(_ text: Swift::String) -> Swift::String {
            text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        }
    }
#endif
