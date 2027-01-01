#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    public import Fleet
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `platform namespace` = Lint.Rule.`platform namespace`(in: .init())

        public static func `platform namespace`(in standing: Fleet::Fleet.Repository.Standing) -> Lint.Rule {
            let platform = standing.platform || standing.layer != nil
            return Lint.Rule(.`platform namespace`(platform: platform), default: .error) { source in
                guard !platform, !Lint.Rule.Scope.File.isManifest(source.address) else { return nil }
                return `Platform Namespace`.sites(in: source.tree)
            }
        }
    }

    internal let platformNamespaceRoots: Swift::Set<Swift::String> = ["POSIX", "Windows", "Darwin", "Linux"]
#endif
