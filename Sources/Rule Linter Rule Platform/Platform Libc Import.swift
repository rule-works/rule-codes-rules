#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    public import Fleet
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `libc import in composition` = Lint.Rule.`libc import in composition`(in: nil)

        public static func `libc import in composition`(
            in repository: Fleet::Fleet.Repository.Coordinate?
        ) -> Lint.Rule {
            let definition = Lint.Definition.`libc import in composition`(
                composition: repository?.kind == .composition,
                package: repository?.name ?? "swift-package"
            )
            return Lint.Rule(definition) { source in
                guard repository?.kind == .composition,
                    let target = Manifest.target(ofPath: source.address),
                    !target.hasSuffix("Shims")
                else { return nil }
                return `Platform Libc Import`.sites(in: source.tree)
            }
        }
    }

    private let platformLibcModules: Swift::Set<Swift::String> = ["Glibc", "Darwin", "Musl", "WinSDK", "ucrt"]

    internal enum `Platform Libc Import` {}

    extension `Platform Libc Import` {
        internal static func sites(in tree: SourceFileSyntax) -> [Lint.Rule.Site] {
            var sites: [Lint.Rule.Site] = []
            Lint.Syntax.walk(in: tree) { node in
                guard let node = node.as(ImportDeclSyntax.self) else { return .visitChildren }
                guard let module = node.path.first?.name.text, platformLibcModules.contains(module) else {
                    return .skipChildren
                }
                sites.append(Lint.Rule.Site(node.path, case: "direct import", ["module": module]))
                return .skipChildren
            }
            return sites
        }
    }
#endif
