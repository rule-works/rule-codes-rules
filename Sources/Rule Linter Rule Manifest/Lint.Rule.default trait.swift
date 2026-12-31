#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Fleet_Manifest
    internal import Rule_Definitions
    internal import SwiftParser
    internal import SwiftSyntax
    internal import Lint_Rule_Package

    extension Lint.Rule {
        public static let `default trait` = Lint.Rule(.`default trait`) { source in
            manifestDefaultTraitSites(source, upstream: nil)
        }

        public static func `default trait`(upstream: Swift::Set<Swift::String>?) -> Lint.Rule {
            guard let upstream else { return .`default trait` }
            return Lint.Rule(.`default trait`(upstream: upstream)) { source in
                manifestDefaultTraitSites(source, upstream: upstream)
            }
        }
    }

    private func manifestDefaultTraitSites(
        _ source: borrowing Lint.Source.Parsed,
        upstream: Swift::Set<Swift::String>?
    ) -> [Lint.Rule.Site]? {
        guard isPackageManifest(source) else { return nil }
        let visitor = ManifestDefaultTraitVisitor(tree: source.tree)
        let traits = upstream.map { $0.sorted().map { "\"\($0)\"" }.joined(separator: ", ") }
        return visitor.defaults.filter { upstream == nil || $0.traits != upstream }.map { declared in
            guard let traits else { return Lint.Rule.Site(at: declared.position) }
            return Lint.Rule.Site(at: declared.position, case: "fork", ["traits": traits])
        }
    }
#endif
