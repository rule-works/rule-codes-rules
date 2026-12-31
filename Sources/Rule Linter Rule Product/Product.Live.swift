#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Linter_Rule_Adapter
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftParser
    internal import SwiftSyntax

    extension Product {
        internal struct Live {
            let graph: Package.Manifest.Declaration
            let adapters: [Swift::String: Swift::String]
        }
    }

    extension Product.Live {
        static let packages: [Swift::String: Swift::String] = [
            "process": "child processes", "file-system": "the disk", "async-http-client": "the network",
        ]

        static let computing: Swift::Set<Swift::String> = [
            "Combine", "CoreGraphics", "CoreText", "CoreTransferable", "CryptoKit", "OSLog", "SwiftUI", "UniformTypeIdentifiers", "os",
        ]

        static let frameworks = Lint.Framework.apple.subtracting(computing).union(["AVFAudio", "FoundationNetworking", "ScreenCaptureKit", "Speech"])

        init(graph: Package.Manifest.Declaration, imports: (Package.Manifest.Declaration.Target) -> Swift::Set<Swift::String>) {
            self.graph = graph
            var adapters: [Swift::String: Swift::String] = [:]
            for target in graph.targets where [.regular, .executable].contains(target.kind) {
                let linked = target.edges.compactMap { edge -> Swift::String? in
                    guard case .product(let name, let package) = edge.reference else { return nil }
                    return Self.packages[package.lowercased()].map { "`\(name)` of `\(package)`, \($0)" }
                }
                let named = imports(target).intersection(Self.frameworks).sorted().map { "`\($0)`" }
                if let first = (linked + named).first { adapters[target.name] = first }
            }
            self.adapters = adapters
        }

        init(root: Swift::String?, graph: Package.Manifest.Declaration) {
            let files = root.flatMap { ManifestPackageSources.of(root: $0) }?.files ?? [:]
            self.init(graph: graph) { target in
                Swift::Set(
                    (files[target.name] ?? [])
                        .compactMap { file in root.flatMap { Lint.Rule.Scope.File.text(at: $0 + "/" + file) } }
                        .flatMap { Lint.Syntax.collect(ImportDeclSyntax.self, in: Parser.parse(source: $0)).compactMap { $0.path.first?.name.text } }
                )
            }
        }

        func path(from test: Package.Manifest.Declaration.Target) -> [Swift::String]? {
            let subject = test.name.hasSuffix(" Tests") ? Swift::String(test.name.dropLast(" Tests".count)) : test.name
            var seen: Swift::Set<Swift::String> = [test.name]
            var paths = [(target: test, names: [test.name])]
            while !paths.isEmpty {
                var longer: [(target: Package.Manifest.Declaration.Target, names: [Swift::String])] = []
                for path in paths {
                    for edge in path.target.edges {
                        guard case .target(let name) = edge.reference, seen.insert(name).inserted,
                            let next = graph.target(named: name)
                        else { continue }
                        if adapters[name] == nil {
                            longer.append((next, path.names + [name]))
                        } else if name != subject {
                            return path.names + [name]
                        }
                    }
                }
                paths = longer
            }
            return nil
        }
    }
#endif
