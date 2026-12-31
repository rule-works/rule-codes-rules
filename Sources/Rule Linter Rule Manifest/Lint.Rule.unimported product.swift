#if Command
    internal import File_System
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Fleet
    internal import Rule_Definitions
    internal import SwiftParser
    internal import SwiftSyntax
    internal import Package

    extension Lint.Rule {
        public static let `unimported product` = Lint.Rule(.`unimported product`) { source in
            unimportedProductSites(source: source)
        }
    }

    internal func unimportedProductSites(source: borrowing Lint.Source.Parsed) -> [Lint.Rule.Site] {
        let runPath = Swift::String(describing: source.path)
        guard runPath == "Package.swift" || runPath.hasSuffix("/Package.swift") else { return [] }
        let filePath = source.file.name.id
        let root = filePath.hasSuffix("/Package.swift") ? Swift::String(filePath.dropLast("/Package.swift".count)) : ""
        let onDisk = !root.isEmpty && Lint.Rule.Scope.File.isDirectory(root)

        let manifest = Package.Manifest.Declaration(tree: source.tree)
        var members: [Swift::String: Swift::Set<Swift::String>] = [:]
        var macros: Swift::Set<Swift::String> = []
        var packages: [Swift::String: (root: Swift::String, targets: [Package.Manifest.Declaration.Target])] = [:]
        let manifests = onDisk ? packageTargetImportEdgeDependencyManifests(root: root, manifest: manifest).paths : []
        for (path, text) in manifests.compactMap({ path in Lint.Rule.Scope.File.text(at: path).map { (path, $0) } }) {
            let dependency = Package.Manifest.Declaration(tree: Parser.parse(source: text))
            for product in dependency.products { members[product.name, default: []].formUnion(product.modules) }
            let compiled = dependency.targets.filter(\.isCompiled)
            let package = (root: Swift::String(path.dropLast("/Package.swift".count)), targets: compiled)
            for target in compiled { packages[Package::Package.Module(of: target.name).name] = package }
            for target in dependency.targets where target.kind == .macro {
                macros.insert(Package::Package.Module(of: target.name).name)
            }
        }

        var sites: [Lint.Rule.Site] = []
        for target in manifest.targets where target.isCompiled {
            guard let folder = target.folder?.portable else { continue }
            var imported: Swift::Set<Swift::String> = []
            var texts: [Swift::String] = []
            if onDisk {
                guard let directory = Path::Path(checking: root + "/" + folder) else { continue }
                let files = manifestSwiftFiles(under: File.Directory(directory))
                guard !files.isEmpty else { continue }
                for (path, text) in files {
                    texts.append(text)
                    let tree = Parser.parse(source: text)
                    let converter = SourceLocationConverter(fileName: path, tree: tree)
                    imported.formUnion(PackageTargetImportEdgeImportVisitor(tree: tree, converter: converter).imports.keys)
                }
            } else {
                let files = source.index.imports.filter { $0.key.portable.hasPrefix(folder + "/") }
                guard !files.isEmpty else { continue }
                imported.formUnion(files.values.joined().map(\.module))
            }
            var seen: Swift::Set<Swift::String> = []
            for edge in target.edges {
                guard case .product(let name, _) = edge.reference else { continue }
                guard seen.insert(name).inserted else { continue }
                let modules = members[name] ?? [Package::Package.Module(of: name).name]
                let expands = !modules.isDisjoint(with: macros) || (members[name] == nil && (name.hasSuffix(" Macros") || name.hasSuffix(" Macro")))
                guard !expands, modules.isDisjoint(with: imported) else { continue }
                guard !texts.contains(where: { unimportedProductNamesLibrary(.init(_unchecked: name), in: $0) }) else { continue }
                let foundByName = modules.contains { module in
                    packages[module].map { unimportedProductFindsByName(module, root: $0.root, targets: $0.targets) } ?? false
                }
                guard !foundByName else { continue }
                sites.append(
                    Lint.Rule.Site(
                        at: target.position,
                        case: "unimported",
                        ["target": target.name, "product": name]
                    )
                )
            }
        }
        return sites
    }

    private func unimportedProductNamesLibrary(_ product: Package::Package.Product.Name, in text: Swift::String) -> Swift::Bool {
        ["lib\(product).dylib", "lib\(product).so", "\(product).dll"].contains { text.contains($0) }
    }

    private func unimportedProductFindsByName(
        _ module: Swift::String,
        root: Swift::String,
        targets: [Package.Manifest.Declaration.Target]
    ) -> Swift::Bool {
        let mangled = "\"$s\(module.utf8.count)\(module)"
        for target in targets where target.kind != .test {
            let own = Package::Package.Module(of: target.name).name == module
            for (_, text) in target.swiftFiles(in: root) {
                if text.contains(mangled) { return true }
                guard own, text.contains("@c") || text.contains("@_cdecl") else { continue }
                let attributes = Lint.Syntax.collect(AttributeSyntax.self, in: Parser.parse(source: text))
                if attributes.contains(where: { ["c", "_cdecl"].contains($0.attributeName.trimmedDescription) }) { return true }
            }
        }
        return false
    }
#endif
