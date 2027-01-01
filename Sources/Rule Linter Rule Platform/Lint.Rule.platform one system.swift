#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    public import Fleet
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `platform one system` = Lint.Rule.`platform one system`(in: .init())

        public static func `platform one system`(in standing: Fleet::Fleet.Repository.Standing) -> Lint.Rule {
            let standard = standing.layer == .standard
            return Lint.Rule(.`platform one system`(standard: standard)) { source in
                guard standard, platformIsLibrarySource(source.path) else { return nil }
                return `Platform One System`.found(in: source.tree).map { found in
                    Lint.Rule.Site(found.node, case: "one system only", ["name": found.name, "condition": found.condition])
                }
            }
        }
    }

    internal func platformIsLibrarySource(_ file: Path::Path) -> Swift::Bool {
        !Lint.Rule.Scope.File.isManifest(file)
            && !file.portable.split(separator: "/", omittingEmptySubsequences: true).contains { $0 == "Tests" || $0 == "Experiments" || $0 == "Examples" || $0.hasPrefix(".") }
    }
#endif
