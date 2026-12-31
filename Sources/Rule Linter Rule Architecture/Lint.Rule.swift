#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Package
    public import Fleet
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `empty target` = Lint.Rule(.`empty target`) { source in
            let empty: Swift::Bool
            let target: Swift::String
            if let sources = ManifestPackageSources.of(source) {
                let relative = ManifestPackageSources.relative(source)
                guard let owner = sources.target(containing: Path::Path(checking: relative)), owner.kind == .regular else { return nil }
                guard let files = sources.files[owner.name], files.first == relative else { return [] }
                let facts = files.compactMap { sources.facts[$0] }
                let declarations = facts.flatMap(\.declarations)
                let namespace =
                    !declarations.isEmpty && Package.Concept(type: [owner.name]) == sources.graph.concept
                    && declarations.allSatisfy { Package.Concept(type: $0.path) == sources.graph.concept }
                empty = !namespace && facts.count == files.count && facts.allSatisfy(\.empty)
                target = owner.name
            } else {
                guard let owner = Manifest.target(ofPath: source.address),
                    !source.file.name.id.split(separator: "/").contains("Tests")
                else { return nil }
                empty = Manifest.Facts(tree: source.tree).empty
                target = owner
            }
            guard empty else { return [] }
            return [
                Lint.Rule.Site(
                    at: AbsolutePosition(utf8Offset: 0),
                    here: "`\(target)` declares nothing; move what it imports to the targets that use it and remove it."
                )
            ]
        }
    }

    extension Lint.Rule {
        public static let `duplicate type path` = Lint.Rule(.`duplicate type path`) { source in
            let relative = ManifestPackageSources.relative(source)
            var seen: Swift::Set<Swift::String> = []
            if let sources = ManifestPackageSources.of(source) {
                guard sources.target(containing: Path::Path(checking: relative))?.kind == .regular else { return nil }
                let earlier = sources.paths.filter { file in
                    file < relative && sources.target(containing: Path::Path(checking: file))?.kind == .regular
                }
                for declaration in earlier.compactMap({ sources.facts[$0] }).flatMap(\.declarations)
                where declaration.isPublic && declaration.kind != .macro {
                    seen.insert(declaration.key)
                }
            } else {
                guard Manifest.target(ofPath: source.address) != nil,
                    !source.file.name.id.split(separator: "/").contains("Tests")
                else { return nil }
            }
            var sites: [Lint.Rule.Site] = []
            for declaration in Manifest.Facts(tree: source.tree).declarations
            where declaration.isPublic && declaration.kind != .macro {
                guard !seen.insert(declaration.key).inserted else { continue }
                let path = declaration.path.joined(separator: ".")
                sites.append(
                    Lint.Rule.Site(
                        at: declaration.position,
                        here: "`\(path)` is declared again here; keep one declaration and remove or rename the other."
                    )
                )
            }
            return sites
        }
    }

    extension Lint.Rule {
        public static let `claimed path owner` = Lint.Rule.`claimed path owner`(in: nil)

        public static func `claimed path owner`(in repository: Fleet::Fleet.Repository.Coordinate?) -> Lint.Rule {
            let name = repository?.name ?? "swift-package"
            let words = architectureClaimWords(of: Package.Name(_unchecked: name))
            let owner = words.map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined()
            let spaced = words.map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
            let layered = repository.map { ($0.kind ?? .control) != .control } ?? false
            let zebra = Manifest.concept(of: Package.Name(_unchecked: name)).text == "zebra"
            let definition = Guidance.Rule<Lint.Place>.`claimed path owner`(
                package: name,
                owner: owner,
                target: spaced,
                layered: layered,
                zebra: zebra
            )
            return Lint.Rule(definition) { source in
                guard let repository, (repository.kind ?? .control) != .control,
                    let target = Manifest.target(ofPath: source.address),
                    !target.hasSuffix("Test Support")
                else { return nil }
                let own = Manifest.Facts(tree: source.tree).declarations.filter(\.isPublic)
                let imported = source.tree.statements.compactMap { $0.item.as(ImportDeclSyntax.self)?.path.trimmedDescription }
                let extendsStandard = architectureImportsItsStandard(
                    source.index.imports.values.joined().map(\.module) + imported,
                    repository: repository
                )
                var claimed = own.contains {
                    architectureClaims($0, repository: repository, extendsStandard: extendsStandard)
                }
                if let sources = ManifestPackageSources.of(source) {
                    let relative = ManifestPackageSources.relative(source)
                    var first: Swift::String?
                    for file in sources.paths {
                        guard sources.target(containing: Path::Path(checking: file))?.name.hasSuffix("Test Support") == false,
                            let declarations = sources.facts[file]?.declarations.filter(\.isPublic), !declarations.isEmpty
                        else { continue }
                        if first == nil { first = file }
                        if declarations.contains(where: {
                            architectureClaims($0, repository: repository, extendsStandard: extendsStandard)
                        }) {
                            claimed = true
                        }
                    }
                    guard first == relative else { return [] }
                }
                guard !claimed, let declaration = own.first else { return [] }
                return [Lint.Rule.Site(at: declaration.position, case: "nothing at the claimed path", ["package": repository.name])]
            }
        }
    }
#endif
