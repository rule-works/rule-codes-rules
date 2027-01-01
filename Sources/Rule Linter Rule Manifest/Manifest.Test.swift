#if Command
    internal import File_System
    internal import Path
    package import Package
    package import Lint
    package import Lint_Place
    internal import Lint_Rule_Scope

    extension Manifest {
        package struct Test: Sendable {
            package let target: Swift::String
            package let base: Swift::String
            package let folders: [Swift::String]
            package let stem: Swift::String
            package let live: Swift::Bool
            package let sources: [Source]?
        }
    }

    extension Manifest.Test {
        package init?(_ source: borrowing Lint.Source.Parsed) {
            if Manifest.isUpstream(source.index.license) { return nil }
            let path = ManifestPackageSources.relative(source)
            let components = path.split(separator: "/").map(Swift::String.init)
            guard let file = components.last, file.hasSuffix(".swift"), file != "Package.swift",
                !components.contains("Fixtures"), !components.contains(where: { $0.hasPrefix(".") })
            else { return nil }
            let graph = Lint.Rule.Scope.File.root(of: source).flatMap(ManifestPackageSources.graph(root:))
            let owner = Path::Path(checking: path).flatMap { graph?.target(at: $0, of: .test) }
            if let owner, let folder = owner.folder {
                self.target = owner.name
                self.base = folder.portable
            } else {
                guard components.first == "Tests", let folder = components.dropFirst().first,
                    folder.hasSuffix(" Tests") || folder.hasSuffix(" Journeys")
                else { return nil }
                self.target = folder
                self.base = "Tests/" + folder
            }
            self.folders = path.dropFirst(base.count + 1).split(separator: "/").dropLast().map(Swift::String.init)
            self.stem = Self.plain(Swift::String(file.dropLast(".swift".count)))
            self.live = Self.isLive(target, in: graph)
            self.sources = Self.sources(of: target, in: graph, among: source.index.imports.keys.map(\.portable))
        }

        package func takes(product: Package::Package.Product.Name, in source: borrowing Lint.Source.Parsed) -> Swift::Bool {
            let graph = Lint.Rule.Scope.File.root(of: source).flatMap(ManifestPackageSources.graph(root:))
            return graph?.target(named: target)?.edges.contains { edge in
                if case .product(let name, package: _) = edge.reference { name == product.underlying } else { false }
            } ?? false
        }

        package var front: Swift::Bool { live || target.hasSuffix(" Journeys") }

        package var subject: Swift::String? {
            stem.hasSuffix(" Tests") ? Swift::String(stem.dropLast(" Tests".count)) : nil
        }

        package static func isLive(_ target: Swift::String, in graph: Package.Manifest.Declaration?) -> Swift::Bool {
            guard target.hasSuffix(" Live Tests") else { return false }
            return graph?.target(named: Swift::String(target.dropLast(" Tests".count))) == nil
        }

        package static func plain(_ name: Swift::String) -> Swift::String {
            name.filter { $0 != "`" }
        }

        private static func sources(
            of target: Swift::String,
            in graph: Package.Manifest.Declaration?,
            among paths: [Swift::String]
        ) -> [Source]? {
            func files(in base: Swift::String) -> [Source] {
                paths.sorted().filter { $0.hasPrefix(base + "/") && $0.hasSuffix(".swift") }.map { path in
                    let components = path.dropFirst(base.count + 1).split(separator: "/").map(Swift::String.init)
                    return Source(
                        folders: Swift::Array(components.dropLast()),
                        stem: plain(Swift::String(components.suffix(1).joined().dropLast(".swift".count)))
                    )
                }
            }
            let front = isLive(target, in: graph) || target.hasSuffix(" Journeys")
            let library = target.hasSuffix(" Tests") ? Swift::String(target.dropLast(" Tests".count)) : target
            guard let graph else {
                let found = files(in: front ? "Sources" : "Sources/" + library)
                return found.isEmpty ? nil : found
            }
            let shipped = graph.targets.filter(\.isShipped)
            let owners: [Package.Manifest.Declaration.Target]
            if front {
                owners = shipped
            } else if let owner = shipped.first(where: { $0.name == library }) {
                owners = [owner]
            } else {
                let edges = graph.target(named: target)?.edges.map(\.reference) ?? []
                owners = shipped.filter { edges.contains(.target($0.name)) }
            }
            let found = owners.compactMap(\.folder).flatMap { files(in: $0.portable) }
            return found.isEmpty ? nil : found
        }
    }
#endif
