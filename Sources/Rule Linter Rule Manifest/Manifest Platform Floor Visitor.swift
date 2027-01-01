#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax
    internal import Lint_Rule_Package

    extension Lint.Rule {
        public static let `platform floor` = Lint.Rule(
            .`platform floor`,
            repair: { source in
                guard isPackageManifest(source) else { return .unchanged }
                let visitor = `Manifest Platform Floor Visitor`(tree: source.tree)
                let declared = visitor.declared
                guard visitor.unmeasured == nil,
                    let package = visitor.package,
                    let repaired = visitor.repaired,
                    !manifestPlatformFloorPlatforms.allSatisfy({ declared?[$0] == "v27" })
                else {
                    return visitor.unmeasured.map { .refused(.ambiguousRepair($0)) } ?? .unchanged
                }
                let rewriter = ManifestPackageCallRewriter(package: package, repaired: repaired)
                return .edits([.rewrite(path: source.path, contents: rewriter.visit(source.tree).description)])
            },
            observe: { source, severity in
                guard isPackageManifest(source) else {
                    return Lint.Rule.Observation(
                        findings: [],
                        coverage: .measured,
                        applicability: .inapplicable
                    )
                }
                let visitor = `Manifest Platform Floor Visitor`(tree: source.tree)
                guard let package = visitor.package else {
                    return Lint.Rule.Observation(findings: [], coverage: .measured)
                }
                if let reason = visitor.unmeasured {
                    return Lint.Rule.Observation(
                        findings: [],
                        coverage: .unmeasured(.unsupportedSourceShape(reason))
                    )
                }
                let declared = visitor.declared
                let definition = Lint.Definition.`platform floor`
                let messages: [Swift::String] =
                    declared == nil
                    ? [definition.rule.message(case: "platforms missing")]
                    : manifestPlatformFloorPlatforms.compactMap { platform in
                        switch declared?[platform] {
                        case .none: definition.rule.message(case: "platform missing", ["platform": platform])
                        case .some("v27"): nil

                        case .some(let version):
                            definition.rule.message(case: "platform version", ["platform": platform, "version": version])
                        }
                    }
                let findings = messages.map { message in
                    source.record(at: package, severity: severity, identifier: "platform floor", message: message)
                }
                return Lint.Rule.Observation(findings: findings, coverage: .measured)
            }
        )
    }

    private func manifestPlatformFloorCanonical(keeping extras: [Swift::String]) -> Swift::String {
        "[\n" + manifestPlatformFloorPlatforms.map { "        .\($0)(.v27),\n" }.joined()
            + extras.map { "        \($0),\n" }.joined() + "    ]"
    }

    private let manifestPlatformFloorPlatforms: [Swift::String] = [
        "macOS", "iOS", "tvOS", "watchOS", "visionOS",
    ]

    internal struct `Manifest Platform Floor Visitor` {
        private(set) var package: AbsolutePosition?
        private(set) var declared: [Swift::String: Swift::String]?
        private(set) var unmeasured: Swift::String?
        private(set) var repaired: FunctionCallExprSyntax?

        init(tree: some SyntaxProtocol) {
            let call = Lint.Syntax.first(
                FunctionCallExprSyntax.self,
                in: tree,
                where: { node in
                    node.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text == "Package"
                }
            )
            if let call { read(call) }
        }
    }

    extension `Manifest Platform Floor Visitor` {

        private mutating func read(_ node: FunctionCallExprSyntax) {
            package = node.positionAfterSkippingLeadingTrivia
            guard let argument = node.arguments.first(where: { $0.label?.text == "platforms" }) else {
                repaired = Self.inserting(into: node)
                return
            }
            guard let array = argument.expression.as(ArrayExprSyntax.self) else {
                unmeasured = "`platforms:` is not an array literal"
                return
            }
            var platforms: [Swift::String: Swift::String] = [:]
            var extras: [Swift::String] = []
            for element in array.elements {
                guard let call = element.expression.as(FunctionCallExprSyntax.self),
                    let name = call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text,
                    let version = call.arguments.first?.expression.as(MemberAccessExprSyntax.self)?
                        .declName.baseName.text
                else {
                    unmeasured = "a `platforms:` element is not `.platform(.version)`"
                    return
                }
                platforms[name] = version
                if !manifestPlatformFloorPlatforms.contains(name) { extras.append(element.expression.trimmedDescription) }
            }
            repaired = Self.replacing(argument, keeping: extras, in: node)
            declared = platforms
        }

        private static func replacing(
            _ platforms: LabeledExprSyntax,
            keeping extras: [Swift::String],
            in node: FunctionCallExprSyntax
        ) -> FunctionCallExprSyntax {
            let canonical = manifestExpression(manifestPlatformFloorCanonical(keeping: extras))
                .with(\.leadingTrivia, platforms.expression.leadingTrivia)
                .with(\.trailingTrivia, platforms.expression.trailingTrivia)
            let arguments = node.arguments.map { $0 == platforms ? platforms.with(\.expression, canonical) : $0 }
            return node.with(\.arguments, LabeledExprListSyntax(arguments))
        }

        private static func inserting(into node: FunctionCallExprSyntax) -> FunctionCallExprSyntax? {
            let labels = ["defaultLocalization", "name"]
            let written = Swift::Set(node.arguments.compactMap { $0.label?.text })
            guard let label = labels.first(where: { written.contains($0) }) else { return nil }
            let arguments = node.arguments.flatMap { argument in
                guard argument.label?.text == label else { return [argument] }
                let platforms = LabeledExprSyntax(
                    leadingTrivia: [.newlines(1), .spaces(4)],
                    label: .identifier("platforms"),
                    colon: .colonToken(trailingTrivia: .space),
                    expression: manifestExpression(manifestPlatformFloorCanonical(keeping: []))
                        .with(\.trailingTrivia, argument.expression.trailingTrivia),
                    trailingComma: argument.trailingComma
                )
                let before = argument.with(\.expression, argument.expression.with(\.trailingTrivia, []))
                return [before.with(\.trailingComma, .commaToken()), platforms]
            }
            return node.with(\.arguments, LabeledExprListSyntax(arguments))
        }
    }

    private final class ManifestPackageCallRewriter: SyntaxRewriter {
        let package: AbsolutePosition
        let repaired: FunctionCallExprSyntax

        init(package: AbsolutePosition, repaired: FunctionCallExprSyntax) {
            self.package = package
            self.repaired = repaired
            super.init(viewMode: .sourceAccurate)
        }

        override func visit(_ node: FunctionCallExprSyntax) -> ExprSyntax {
            node.positionAfterSkippingLeadingTrivia == package ? ExprSyntax(repaired) : super.visit(node)
        }
    }
#endif
