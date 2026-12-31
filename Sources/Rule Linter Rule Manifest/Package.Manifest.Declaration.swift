#if Command
    internal import File_System
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    package import Package
    package import Path
    package import Package_Manager_Syntax
    internal import SwiftParser
    internal import SwiftSyntax
    internal import Lint_Rule_Package

    extension Package.Manifest.Declaration {
        package var concept: Package.Concept? {
            guard let name else { return nil }
            let concepts = Manifest.concepts(of: Package.Name(_unchecked: name))
            return concepts.first { concept in
                targets.contains { $0.kind == .regular && Package.Concept(type: [$0.name]) == concept }
            } ?? concepts.last
        }
    }

    extension Package.Manifest.Declaration {
        package func target(at file: Path::Path, of kind: Package.Manifest.Target.Kind? = nil) -> Target? {
            targets.filter { kind == nil || $0.kind == kind }.compactMap { target in target.folder.map { (target: target, folder: $0.portable) } }
                .filter { file.portable.hasPrefix($0.folder + "/") }.max { $0.folder.count < $1.folder.count }?.target
        }

        package var primaryTarget: Target? {
            guard let concept else { return nil }
            return targets.first { $0.kind == .regular && Package.Concept(type: [$0.name]) == concept }
        }

        internal var primaryProduct: Product? {
            guard let concept else { return nil }
            return products.first { Package.Concept(type: [$0.name]) == concept }
        }
    }

    extension Package.Manifest.Declaration {
        package func support(giving product: Package::Package.Product.Name, of package: Swift::String, root: Swift::String) -> Swift::String? {
            let named = dependencies.first { $0.names.contains(package.lowercased()) }
            guard let named, let checkout = manifestCheckout(of: named, root: root),
                let upstream = ManifestPackageSources.graph(root: checkout),
                let asked = upstream.products.first(where: { $0.name == product.underlying }), !asked.targets.isEmpty
            else { return nil }
            let modules = Swift::Set(asked.targets.map { Package::Package.Module(of: $0).name })
            return upstream.products.first {
                manifestIsTestSupport($0.name) && modules.isSubset(of: upstream.given(by: $0.targets, checkout: checkout))
            }?.name
        }

        private func given(by members: [Swift::String], checkout: Swift::String) -> Swift::Set<Swift::String> {
            let owners = Swift::Dictionary(grouping: targets) { Package::Package.Module(of: $0.name).name }
            var given: Swift::Set<Swift::String> = []
            var stack = members.map { Package::Package.Module(of: $0).name }
            while let module = stack.popLast() {
                guard given.insert(module).inserted,
                    let owner = owners[module]?.first
                else { continue }
                for (_, text) in owner.swiftFiles(in: checkout) {
                    stack += Lint.Syntax.collect(ImportDeclSyntax.self, in: Parser.parse(source: text)).filter { node in
                        node.importKindSpecifier == nil
                            && node.attributes.contains {
                                $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "_exported"
                            }
                    }.compactMap { $0.path.first?.name.text }
                }
            }
            return given
        }
    }
#endif
