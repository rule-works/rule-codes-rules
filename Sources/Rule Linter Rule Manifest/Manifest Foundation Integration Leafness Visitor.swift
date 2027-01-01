#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax
    internal import Lint_Rule_Package

    extension Lint.Rule {
        public static let `foundation integration leaf target` = Lint.Rule(
            .`foundation integration leaf target`,
            observe: { source, severity in
                guard isPackageManifest(source) else {
                    return Lint.Rule.Observation(
                        findings: [],
                        coverage: .measured,
                        applicability: .inapplicable
                    )
                }
                let visitor = `Manifest Foundation Integration Leafness Visitor`(of: source.tree)
                visitor.read(source.tree)
                let findings = visitor.exposed().map { position in
                    return source.record(
                        at: position,
                        severity: severity,
                        identifier: "foundation integration leaf target",
                        message: Lint.Definition.`foundation integration leaf target`.rule.message()
                    )
                }
                let coverage: Lint.Rule.Coverage =
                    visitor.unhandledSourceShape.map {
                        .unmeasured(.unsupportedSourceShape($0))
                    } ?? .measured
                return Lint.Rule.Observation(findings: findings, coverage: coverage)
            }
        )
    }

    private let manifestFoundationIntegrationTargetFactories: Swift::Set<Swift::String> = [
        "target", "testTarget", "executableTarget", "macro", "plugin",
    ]

    private let manifestFoundationIntegrationSuffix = " Foundation Integration"

    internal final class `Manifest Foundation Integration Leafness Visitor` {
        private var foundationIntegrationTargets: [FoundationIntegrationTarget] = []

        private var dependencyEdgesByDepender: [Swift::String: Swift::Set<Swift::String>] = [:]

        private var leafProductTargetLists: [[Swift::String]] = []
        private(set) var unhandledSourceShape: Swift::String?
        private let reader: Package.Manifest.Reader

        internal init(of file: SourceFileSyntax) {
            reader = Package.Manifest.Reader(of: file)
        }
    }

    private func manifestFoundationIntegrationDependency(
        _ expression: ExprSyntax,
        reader: Package.Manifest.Reader,
        visited: Swift::Set<Swift::String> = [],
        unhandledSourceShape: inout Swift::String?
    ) -> (handled: Swift::Bool, localTarget: Swift::String?) {
        if let literal = expression.as(StringLiteralExprSyntax.self) {
            guard let text = literal.content else {
                unhandledSourceShape =
                    unhandledSourceShape ?? "interpolated target dependency '\(expression.trimmedDescription)'"
                return (false, nil)
            }
            return (true, text)
        }

        if let call = expression.as(FunctionCallExprSyntax.self),
            let member = call.calledExpression.as(MemberAccessExprSyntax.self)
        {
            switch member.declName.baseName.text {
            case "target", "byName":
                guard
                    let nameArgument = call.arguments.first(where: {
                        $0.label?.text == "name" || $0.label == nil
                    }),
                    let name = reader.text(nameArgument.expression, unhandled: &unhandledSourceShape)
                else { return (false, nil) }
                return (true, name)

            case "product", "plugin":
                return (true, nil)

            default:
                break
            }
        }

        if let member = expression.as(MemberAccessExprSyntax.self), member.base == nil {
            let name = member.declName.baseName.text
            guard !visited.contains(name), let body = reader.dependencies[name] else {
                unhandledSourceShape =
                    unhandledSourceShape ?? "unresolved target dependency accessor '\(name)'"
                return (false, nil)
            }
            return manifestFoundationIntegrationDependency(
                body,
                reader: reader,
                visited: visited.union([name]),
                unhandledSourceShape: &unhandledSourceShape
            )
        }

        unhandledSourceShape =
            unhandledSourceShape
            ?? "unhandled target dependency '\(expression.trimmedDescription)'"
        return (false, nil)
    }

    extension `Manifest Foundation Integration Leafness Visitor` {

        private struct FoundationIntegrationTarget {
            let name: Swift::String
            let position: AbsolutePosition
        }

        internal func read(_ tree: some SyntaxProtocol) {
            for node in Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree) {
                read(node)
            }
        }

        private func read(_ node: FunctionCallExprSyntax) {
            guard let member = node.calledExpression.as(MemberAccessExprSyntax.self) else {
                return
            }
            let calleeName = member.declName.baseName.text
            if calleeName == "library" || calleeName == "executable" {
                recordLeafProduct(node)
            } else if manifestFoundationIntegrationTargetFactories.contains(calleeName),
                !Package.Manifest.Call(node).isDependency
            {
                recordTargetDecl(node)
            }
        }

        private func recordLeafProduct(_ node: FunctionCallExprSyntax) {
            for argument in node.arguments where argument.label?.text == "targets" {
                guard let array = argument.expression.as(ArrayExprSyntax.self) else {
                    unhandledSourceShape =
                        "computed product targets '\(argument.expression.trimmedDescription)'"
                    continue
                }
                var names: [Swift::String] = []
                for element in array.elements {
                    guard
                        let text = reader.text(element.expression, unhandled: &unhandledSourceShape)
                    else { continue }
                    names.append(text)
                }
                leafProductTargetLists.append(names)
            }
        }

        private func recordTargetDecl(_ node: FunctionCallExprSyntax) {
            guard
                let nameArgument = node.arguments.first(where: { $0.label?.text == "name" }),
                let name = reader.text(nameArgument.expression, unhandled: &unhandledSourceShape)
            else { return }

            if name.hasSuffix(manifestFoundationIntegrationSuffix) {
                foundationIntegrationTargets.append(
                    FoundationIntegrationTarget(
                        name: name,
                        position: nameArgument.expression.positionAfterSkippingLeadingTrivia
                    )
                )
            }

            var referenced: Swift::Set<Swift::String> = []
            for argument in node.arguments where argument.label?.text == "dependencies" {
                guard let array = argument.expression.as(ArrayExprSyntax.self) else {
                    unhandledSourceShape =
                        "computed target dependencies '\(argument.expression.trimmedDescription)'"
                    continue
                }
                for element in array.elements {
                    let resolution = manifestFoundationIntegrationDependency(
                        element.expression,
                        reader: reader,
                        unhandledSourceShape: &unhandledSourceShape
                    )
                    guard resolution.handled else { continue }
                    if let target = resolution.localTarget {
                        referenced.insert(target)
                    }
                }
            }
            let isTestTarget =
                node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "testTarget"
            guard !isTestTarget else { return }
            dependencyEdgesByDepender[name, default: []].formUnion(referenced)
        }

        internal func exposed() -> [AbsolutePosition] {
            let leafProductTargets = Swift::Set(leafProductTargetLists.compactMap { $0.count == 1 ? $0.first : nil })
            var dependers: [Swift::String: Swift::Set<Swift::String>] = [:]
            for (depender, referenced) in dependencyEdgesByDepender {
                for name in referenced { dependers[name, default: []].insert(depender) }
            }
            return foundationIntegrationTargets.filter { target in
                !leafProductTargets.contains(target.name)
                    || !(dependers[target.name] ?? []).subtracting([target.name]).isEmpty
            }.map(\.position)
        }
    }
#endif
