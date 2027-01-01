#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftParser
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `test run trait` = Lint.Rule(
            .`test run trait`,
            default: .error,
            repair: { source in
                if testingIsCounted(source) {
                    let limits = `Testing Time Limits`(in: source.tree, watched: true)
                    guard !limits.changes.isEmpty else { return .unchanged }
                    return .edits([.rewrite(path: source.path, contents: limits.rewritten(source.tree))])
                }
                guard let test = Manifest.Test(source), !test.live else { return .unchanged }
                let limits = `Testing Time Limits`(in: source.tree)
                guard !limits.changes.isEmpty else { return .unchanged }
                var contents = limits.rewritten(source.tree)
                var edits: [Lint.Rule.Repair.Edit<Path::Path, Swift::String>] = []
                if limits.writesHang {
                    let importing = `Testing Hang Import`(in: source.tree)
                    if !importing.isWritten {
                        switch testingHangManifest(of: test, in: source) {
                        case nil:
                            return .refused(.unsupportedSourceShape("the manifest of this test target could not be read"))

                        case .refused(let reason):
                            return .refused(.unsupportedSourceShape(reason))

                        case .written(let manifest):
                            edits.append(.rewrite(path: "Package.swift", contents: manifest))

                        case .taken:
                            break
                        }
                        guard let imported = importing.added(to: Parser.parse(source: contents)) else {
                            return .refused(.unsupportedSourceShape("the file does not import Testing"))
                        }
                        contents = imported
                    }
                }
                return .edits([.rewrite(path: source.path, contents: contents)] + edits)
            },
            sites: { source in
                if testingIsCounted(source) {
                    let limits = `Testing Time Limits`(in: source.tree, watched: true)
                    let own = Swift::Set(limits.replaced.map(\.position))
                    return `Testing Run Trait`.found(in: source.tree).filter { own.contains($0.position) }
                }
                guard let test = Manifest.Test(source), !test.live else { return [] }
                let limits = `Testing Time Limits`(in: source.tree)
                var kept = limits.kept.reduce(into: [AbsolutePosition: Swift::String]()) { $0[$1.argument.position] = $1.reason }
                if limits.writesHang, !`Testing Hang Import`(in: source.tree).isWritten {
                    let blocked: Swift::String? =
                        if case .refused(let reason) = testingHangManifest(of: test, in: source) { reason } else { nil }
                    if let blocked {
                        for argument in limits.replaced { kept[argument.position] = blocked }
                    }
                }
                return `Testing Run Trait`.found(in: source.tree).map { site in
                    kept[site.position].map { Lint.Rule.Site(at: site.position, case: "time limit kept", ["reason": $0]) } ?? site
                }
            }
        )
    }

    private func testingIsCounted(_ source: borrowing Lint.Source.Parsed) -> Swift::Bool {
        !Manifest.isUpstream(source.index.license) && ManifestPackageSources.relative(source).hasPrefix("Tests/Allocations/")
    }

    private func testingHangManifest(of test: Manifest.Test, in source: borrowing Lint.Source.Parsed) -> `Testing Hang Manifest`? {
        guard let root = Lint.Rule.Scope.File.root(of: source),
            let text = Lint.Rule.Scope.File.text(at: root + "/Package.swift")
        else { return nil }
        let imports = Lint.Source.Index.collect(from: source.tree, path: source.path).imports[source.path] ?? []
        return `Testing Hang Manifest`(text, target: test.target, guards: imports.first { $0.module == "Testing" }?.clauses ?? [])
    }
#endif
