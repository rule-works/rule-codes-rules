#if Command
    internal import Lint
    internal import Lint_Place
    internal import Package
    internal import Package_Graph_Syntax
    internal import Rule_Definitions
    internal import SwiftParser
    internal import SwiftSyntax

    internal func manifestTargetSourceGate(
        _ target: Swift::String,
        in sources: ManifestPackageSources?,
        declared: Swift::Set<Swift::String>
    ) -> Swift::Set<Swift::String> {
        guard let sources, let files = sources.files[target] else { return [] }
        return Package.Trait.Gate.traits(of: files.compactMap { sources.facts[$0]?.gate }, declared: declared)
    }

    internal func manifestTraitConditionalProductDependencyFindings(
        _ graph: Package.Manifest.Declaration,
        gate: (Swift::String) -> Swift::Set<Swift::String>
    ) -> [(position: AbsolutePosition, message: Swift::String)] {
        let definition = Lint.Definition.`trait conditional product dependency`
        let implied = Swift::Set(graph.enabled.values.joined())
        var findings: [(position: AbsolutePosition, message: Swift::String)] = []
        for target in graph.targets where [.regular, .macro].contains(target.kind) {
            let products = target.edges.filter { edge in
                guard case .product = edge.reference else { return false }
                return true
            }
            guard !products.isEmpty else { continue }
            let sourceGate = gate(target.name)
            for edge in products {
                if edge.gated {
                    let reached = edge.traits.filter(implied.contains)
                    guard !reached.isEmpty else { continue }
                    findings.append(
                        (
                            edge.position,
                            definition.rule.message(
                                case: "implied trait",
                                ["target": target.name, "traits": reached.map { "`\($0)`" }.joined(separator: ", ")]
                            )
                        )
                    )
                } else if let traits = manifestTraitConditionalProductDependencyMissing(sourceGate, implied: implied) {
                    findings.append(
                        (
                            edge.position,
                            definition.rule.message(
                                case: "missing condition",
                                [
                                    "target": target.name,
                                    "traits": traits.map { "`\($0)`" }.joined(separator: " or "),
                                    "list": traits.map { "\"\($0)\"" }.joined(separator: ", "),
                                ]
                            )
                        )
                    )
                }
            }
        }
        return findings
    }

    internal func manifestTraitConditionalProductDependencyMissing(
        _ sourceGate: Swift::Set<Swift::String>,
        implied: Swift::Set<Swift::String>
    ) -> [Swift::String]? {
        guard !sourceGate.isEmpty, sourceGate.isDisjoint(with: implied) else { return nil }
        return sourceGate.sorted()
    }

    internal func manifestTraitConditionalProductDependencyRepairs(
        _ graph: Package.Manifest.Declaration,
        gate: (Swift::String) -> Swift::Set<Swift::String>
    ) -> [AbsolutePosition: [Swift::String]] {
        let implied = Swift::Set(graph.enabled.values.joined())
        var wanted: [AbsolutePosition: [Swift::String]] = [:]
        var shared: Swift::Set<AbsolutePosition> = []
        for target in graph.targets {
            let sourceGate = gate(target.name)
            for edge in target.edges {
                guard case .product = edge.reference, !edge.gated,
                    [.regular, .macro].contains(target.kind),
                    let traits = manifestTraitConditionalProductDependencyMissing(sourceGate, implied: implied)
                else {
                    shared.insert(edge.position)
                    continue
                }
                if let earlier = wanted[edge.position], earlier != traits { shared.insert(edge.position) }
                wanted[edge.position] = traits
            }
        }
        return wanted.filter { !shared.contains($0.key) }
    }

    internal func manifestTraitConditionalProductDependencyFixed(
        _ tree: SourceFileSyntax,
        repairs: [AbsolutePosition: [Swift::String]]
    ) -> Swift::String? {
        guard !repairs.isEmpty else { return nil }
        let rewriter = ManifestTraitConditionRewriter(repairs: repairs)
        let rewritten = rewriter.visit(tree)
        guard rewriter.changed else { return nil }
        return rewritten.description
    }

    internal func manifestExpression(_ text: Swift::String) -> ExprSyntax {
        var parser = Parser(text)
        return ExprSyntax.parse(from: &parser)
    }

    private final class ManifestTraitConditionRewriter: SyntaxRewriter {
        let repairs: [AbsolutePosition: [Swift::String]]
        var changed = false

        init(repairs: [AbsolutePosition: [Swift::String]]) {
            self.repairs = repairs
            super.init(viewMode: .sourceAccurate)
        }

        override func visit(_ node: FunctionCallExprSyntax) -> ExprSyntax {
            guard let traits = repairs[node.positionAfterSkippingLeadingTrivia],
                node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "product",
                let last = node.arguments.last
            else { return super.visit(node) }
            let list = "[" + traits.map { "\"\($0)\"" }.joined(separator: ", ") + "]"
            var arguments = Swift::Array(node.arguments)
            if let index = arguments.firstIndex(where: { $0.label?.text == "condition" }) {
                guard let when = arguments[index].expression.as(FunctionCallExprSyntax.self),
                    when.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "when",
                    !when.arguments.contains(where: { $0.label?.text == "traits" }),
                    let inner = when.arguments.last
                else { return super.visit(node) }
                var members = Swift::Array(when.arguments.dropLast())
                members.append(inner.with(\.trailingComma, .commaToken(trailingTrivia: .space)))
                members.append(
                    LabeledExprSyntax(
                        label: .identifier("traits"),
                        colon: .colonToken(trailingTrivia: .space),
                        expression: manifestExpression(list)
                    )
                    .with(\.trailingComma, inner.trailingComma.map { _ in .commaToken() })
                )
                arguments[index] = arguments[index].with(
                    \.expression,
                    ExprSyntax(when.with(\.arguments, LabeledExprListSyntax(members)))
                )
            } else {
                let multiline = last.leadingTrivia.contains(where: \.isNewline)
                arguments = arguments.dropLast()
                arguments.append(last.with(\.trailingComma, .commaToken(trailingTrivia: multiline ? [] : .space)))
                arguments.append(
                    LabeledExprSyntax(
                        label: .identifier("condition"),
                        colon: .colonToken(trailingTrivia: .space),
                        expression: manifestExpression(".when(traits: " + list + ")")
                    )
                    .with(\.leadingTrivia, multiline ? last.leadingTrivia : [])
                    .with(\.trailingComma, last.trailingComma.map { _ in .commaToken() })
                )
            }
            changed = true
            return ExprSyntax(node.with(\.arguments, LabeledExprListSyntax(arguments)))
        }
    }
#endif
