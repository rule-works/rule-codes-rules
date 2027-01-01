#if Command
    internal import File_System
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import Package_Manager_Syntax
    internal import Path
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftParser
    internal import SwiftSyntax
    internal import Synchronization
    internal import Fleet

    internal enum `Platform Embedded Build` {}

    extension `Platform Embedded Build` {
        // SAFETY: guards a cache of the targets of each package that are built for Embedded, shared by parallel rule checks.
        private static let cache = Mutex<[Swift::String: [Fleet::Fleet.Repository.Embedded?: Swift::Set<Swift::String>]]>([:])

        static func inferred(_ place: Lint.Place) -> Fleet::Fleet.Repository.Embedded? {
            place.repository?.kind == Fleet::Fleet.Kind.atom.name ? .every : nil
        }

        static func compiles(_ source: borrowing Lint.Source.Parsed, embedded: Fleet::Fleet.Repository.Embedded?) -> Swift::Bool {
            guard platformIsLibrarySource(source.path) else { return false }
            let segments = source.path.portable.split(separator: "/", omittingEmptySubsequences: true).filter { $0 != "." }
            guard let anchor = segments.firstIndex(of: "Sources"), anchor + 2 < segments.count else { return false }
            guard var root = manifestPackageRoot(source) else { return named(Swift::String(segments[anchor + 1]), in: embedded) }
            let nested = root + "/" + segments[..<anchor].joined(separator: "/")
            if anchor > 0, Lint.Rule.Scope.File.isFile(nested + "/Package.swift") { root = nested }
            guard let sources = ManifestPackageSources.of(root: root),
                let path = Path::Path(checking: segments[anchor...].joined(separator: "/")),
                let target = sources.target(containing: path)
            else { return named(Swift::String(segments[anchor + 1]), in: embedded) }
            return built(sources, root: root, embedded: embedded).contains(target.name)
        }

        private static func named(_ target: Swift::String, in embedded: Fleet::Fleet.Repository.Embedded?) -> Swift::Bool {
            switch embedded {
            case .every: !isAside(target)
            case .target(let name): target == name
            case nil: false
            }
        }

        private static func isAside(_ target: Swift::String) -> Swift::Bool {
            target.hasSuffix("Integration") || target.hasSuffix("Test Support")
        }

        private static func built(
            _ sources: ManifestPackageSources,
            root: Swift::String,
            embedded: Fleet::Fleet.Repository.Embedded?
        ) -> Swift::Set<Swift::String> {
            if let hit = cache.withLock({ $0[root]?[embedded] }) { return hit }
            let graph = sources.graph
            var seeds = graph.targets.filter(manifestIsEmbeddedTests).map(\.name)
            seeds += taken(by: webClient(of: graph, root: root), from: graph)
            if graph.name?.hasSuffix("-web") == true {
                seeds += graph.targets.filter(\.isShipped).map(\.name)
            }
            switch embedded {
            case .every: seeds += graph.targets.filter { isLibrary($0, of: sources, root: root) }.map(\.name)
            case .target(let name): seeds.append(name)
            case nil: break
            }
            var built: Swift::Set<Swift::String> = []
            while let name = seeds.popLast() {
                guard let target = graph.target(named: name), target.kind != .macro, built.insert(name).inserted else { continue }
                for edge in target.edges {
                    if case .target(let next) = edge.reference { seeds.append(next) }
                }
            }
            cache.withLock { $0[root, default: [:]][embedded] = built }
            return built
        }

        private static func isLibrary(
            _ target: Package.Manifest.Declaration.Target,
            of sources: ManifestPackageSources,
            root: Swift::String
        ) -> Swift::Bool {
            guard target.kind == .regular, !isAside(target.name), !linksSyntax(target, in: sources.graph) else { return false }
            return !(sources.files[target.name] ?? []).contains { file in
                Lint.Rule.Scope.File.text(at: root + "/" + file).map(importsTestFramework) ?? false
            }
        }

        private static func linksSyntax(_ target: Package.Manifest.Declaration.Target, in graph: Package.Manifest.Declaration) -> Swift::Bool {
            var seen: Swift::Set<Swift::String> = [target.name]
            var waiting = [target]
            while let next = waiting.popLast() {
                if next.kind == .macro { return true }
                for edge in next.edges {
                    switch edge.reference {
                    case .product(_, let package):
                        if package.lowercased() == "swift-syntax" { return true }

                    case .target(let name):
                        if seen.insert(name).inserted, let local = graph.target(named: name) { waiting.append(local) }
                    }
                }
            }
            return false
        }

        private static func importsTestFramework(_ text: Swift::String) -> Swift::Bool {
            Parser.parse(source: text).statements.contains { statement in
                guard let imported = statement.item.as(ImportDeclSyntax.self) else { return false }
                let module = imported.path.first?.name.text
                return module == "Testing" || module == "XCTest"
            }
        }

        private static func webClient(of graph: Package.Manifest.Declaration, root: Swift::String) -> [Package.Manifest.Declaration] {
            let directory: File.Directory
            do {
                directory = try File.Directory(validating: root)
            } catch {
                return []
            }
            return Lint.Rule.Scope.File.entries(in: directory)
                .filter { $0.hasSuffix("-web") }
                .compactMap { ManifestPackageSources.graph(root: root + "/" + $0) }
        }

        private static func taken(by clients: [Package.Manifest.Declaration], from graph: Package.Manifest.Declaration) -> [Swift::String] {
            var products: Swift::Set<Swift::String> = []
            for edge in clients.flatMap(\.targets).flatMap(\.edges) {
                if case .product(let name, _) = edge.reference { products.insert(name) }
            }
            return graph.products.filter { products.contains($0.name) }.flatMap(\.targets)
        }
    }
#endif
