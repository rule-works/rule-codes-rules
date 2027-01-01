#if Command
    internal import Lint
    internal import Lint_Place
    internal import Package
    internal import Rule_Definitions
    internal import SwiftSyntax

    internal func manifestNoPrimaryTargetMessage(_ graph: Package.Manifest.Declaration, package: Swift::String) -> Swift::String? {
        let definition = Lint.Definition.`no primary target`
        guard let primary = graph.primaryTarget else {
            let concept = graph.concept
            if packageTargetImportEdgeToolchainModules.contains(where: { Package.Concept(type: [$0]) == concept }) {
                return nil
            }
            if manifestSplitsAreas(graph, package: package) { return nil }
            let products = graph.products.map { "`\($0.name)`" }.joined(separator: ", ")
            return definition.rule.message(case: "no target", ["package": package, "products": products])
        }
        if let product = graph.primaryProduct, product.targets.contains(primary.name) { return nil }
        if let product = graph.primaryProduct {
            return definition.rule.message(here: "The product `\(product.name)` does not hold the target `\(primary.name)`.")
        }
        return definition.rule.message(
            here: "No library product exposes `\(primary.name)`; add `.library(name: \"\(primary.name)\", "
                + "targets: [\"\(primary.name)\"])`."
        )
    }

    private func manifestSplitsAreas(_ graph: Package.Manifest.Declaration, package: Swift::String) -> Swift::Bool {
        let name = package.lowercased().split(separator: "-")
        guard let publisher = name.first, graph.products.count > 1 else { return false }
        let isSplit = graph.products.allSatisfy { product in
            let words = product.name.lowercased().split(separator: " ")
            return words.count > name.count && words.starts(with: name)
        }
        return isSplit
            && graph.targets.contains { target in
                target.kind == .regular
                    && target.edges.contains { edge in
                        guard case .product(let product, let owner) = edge.reference, owner != package else { return false }
                        let words = product.lowercased().split(separator: " ")
                        return words.first == publisher && !words.starts(with: name) && words.contains(name.dropFirst())
                    }
            }
    }
#endif
