#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    package import SwiftSyntax

    package struct PackageTargetImportEdgeImportVisitor {

        package private(set) var imports: [Swift::String: Swift::Int] = [:]

        package init(tree: some SyntaxProtocol, converter: SourceLocationConverter) {
            for node in Lint.Syntax.collect(ImportDeclSyntax.self, in: tree) {
                for module in node.path.prefix(1).map(\.name.text) where imports[module] == nil {
                    imports[module] = converter.location(for: node.positionAfterSkippingLeadingTrivia).line
                }
            }
        }
    }
#endif
