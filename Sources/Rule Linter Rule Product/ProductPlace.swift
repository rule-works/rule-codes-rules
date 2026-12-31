#if Command
    package import Lint
    package import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Linter_Rule_Manifest

    package struct ProductPlace: Sendable {
        package let target: Swift::String
        package let test: Swift::Bool
        package let leaf: Swift::Bool
        package let primary: Swift::Bool
    }

    extension ProductPlace {
        internal static let coreRoles: Swift::Set<Swift::String> = ["Words", "View", "SQL", "Schema", "API", "Remote"]

        internal static let interfaceRoles: Swift::Set<Swift::String> = ["SwiftUI", "App", "Intents"]

        package init?(_ source: borrowing Lint.Source.Parsed) {
            let components = source.path.portable.split(separator: "/", omittingEmptySubsequences: true)
                .filter { $0 != "." }.map(Swift::String.init)
            let outer = components.prefix { $0 != "Sources" && $0 != "Tests" }
            let inner = components.dropFirst(outer.count)
            guard let target = inner.dropFirst().dropLast().first else { return nil }
            self.target = target
            self.test = inner.first == "Tests"
            var root = Lint.Rule.Scope.File.root(of: source)
            if !outer.isEmpty, let base = root { root = base + "/" + outer.joined(separator: "/") }
            let manifest = root.flatMap { Lint.Rule.Scope.File.text(at: $0 + "/Package.swift") }
            self.leaf = !outer.isEmpty || manifest?.contains("path: \"..\"") == true
            self.primary = root.flatMap { ManifestPackageSources.of(root: $0) }?.graph.primaryTarget?.name == target
        }

        package var role: Swift::String {
            target.split(separator: " ").suffix(1).joined()
        }

        package var core: Swift::Bool {
            !leaf && !test && (primary || Self.coreRoles.contains(role))
        }

        internal static let nonAdapterRoles: Swift::Set<Swift::String> = coreRoles.union(interfaceRoles).union([
            "Store", "Feature", "Dependency", "HTML", "Site", "MCP", "Command", "Support", "Integration", "Server",
        ])

        package var adapter: Swift::Bool {
            !test && !primary && target.contains(" ") && !Self.nonAdapterRoles.contains(role)
        }

        package var shippedRoot: Swift::Bool { !leaf && !test }
    }
#endif
