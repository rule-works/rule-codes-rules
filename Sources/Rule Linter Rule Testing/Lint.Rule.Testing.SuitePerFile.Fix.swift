#if Command
    internal import File_System
    internal import Lint
    internal import Path
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftParser
    internal import SwiftSyntax

    internal func testingSuitePerFileRepair(_ source: borrowing Lint.Source.Parsed) -> Lint.Rule.Repair.Proposal {
        var merge = `Testing Suite Merge`(of: source.tree)
        guard let test = Manifest.Test(source), !merge.outline.tests.isEmpty else { return .unchanged }
        let known = Swift::Set(source.index.imports.keys.map(\.portable))
        let home = testingSuiteHome(of: test, suites: merge.outline.suites, known: known)
        var before: [CodeBlockItemSyntax] = []
        var after: [CodeBlockItemSyntax] = []
        var isFound = false
        for statement in source.tree.statements {
            guard let taken = merge.takes(statement) else { return .unchanged }
            if taken { isFound = true } else if isFound { after.append(statement) } else { before.append(statement) }
        }
        guard isFound, let own = merge.suiteAttributes, let inherited = testingHostAttributes(merge, test: test, source: source),
            merge.isUnambiguous,
            !testingSuiteReadsHost(merge, index: source.index),
            !testingSuiteIsNamedElsewhere(merge, name: home.stem, test: test, source: source)
        else { return .unchanged }
        let attributes = inherited.filter { !own.contains($0) }.map { $0 + "\n" }.joined() + own
        let rewriter = TestingSuiteReferenceRewriter(dissolved: merge.dissolved, name: home.stem)
        func text(_ statement: CodeBlockItemSyntax) -> Swift::String { rewriter.rewrite(Syntax(statement)).description }
        var contents = before.map(text).joined()
        contents += (contents.isEmpty ? "" : "\n\n") + attributes + " struct `\(home.stem)` {"
        for member in merge.members {
            let written = rewriter.rewrite(Syntax(member.with(\.semicolon, nil))).description
            contents += written.first?.isNewline == true ? written : "\n    " + written
        }
        contents += "\n}" + after.map(text).joined() + "\n"
        guard !rewriter.isAmbiguous else { return .unchanged }
        var edits: [Lint.Rule.Repair.Edit<Path::Path, Swift::String>] = [.rewrite(path: source.path, contents: contents)]
        edits += [home.path].filter { $0 != ManifestPackageSources.relative(source) }.compactMap { Path::Path(checking: $0) }
            .map { .move(from: source.path, to: $0) }
        return .edits(edits)
    }

    private func testingSuiteHome(
        of test: Manifest.Test,
        suites: [`Testing Outline`.Suite],
        known: Swift::Set<Swift::String>
    ) -> (stem: Swift::String, path: Swift::String) {
        func path(_ folders: [Swift::String], _ stem: Swift::String) -> Swift::String {
            ([test.base] + folders + [stem + ".swift"]).joined(separator: "/")
        }
        let sources = test.sources ?? []
        let stays = (test.stem, path(test.folders, test.stem))
        guard !sources.contains(where: { $0.stem == test.subject }) else { return stays }
        var subjects: Swift::Set<Swift::String> = []
        for suite in suites {
            for name in testingPrefixes(suite.names).map({ $0.joined(separator: ".") }) {
                for ending in [" Tests", ".Test", ".Tests"] where name.hasSuffix(ending) {
                    subjects.insert(Swift::String(name.dropLast(ending.count)))
                }
            }
        }
        let homes = sources.filter { subjects.contains($0.stem) }
        guard homes.count == 1, let only = homes.first else { return stays }
        let moved = path(test.front ? test.folders : only.folders, only.stem + " Tests")
        return known.contains(moved) ? stays : (only.stem + " Tests", moved)
    }

    private func testingHostAttributes(
        _ merge: `Testing Suite Merge`,
        test: Manifest.Test,
        source: borrowing Lint.Source.Parsed
    ) -> [Swift::String]? {
        guard !merge.hosts.isEmpty, let root = Lint.Rule.Scope.File.root(of: source),
            let folder = Path::Path(checking: root + "/" + test.base)
        else { return [] }
        let hosts = Swift::Set(merge.hosts.flatMap(testingPrefixes))
        let names = hosts.compactMap(\.last)
        var inherited: [Swift::String] = []
        var hasTraits = false
        for (_, text) in manifestSwiftFiles(under: File.Directory(folder)) where names.contains(where: text.contains) {
            Lint.Syntax.walk(in: Parser.parse(source: text)) { node in
                if node.is(FunctionDeclSyntax.self) { return .skipChildren }
                guard let type = `Testing Outline`.type(node),
                    hosts.contains(`Testing Outline`.names(of: node) + [Manifest.Test.plain(type.name.text)])
                else { return .visitChildren }
                for case .attribute(let attribute) in type.attributes {
                    if !["Suite", "Testing.Suite"].contains(attribute.attributeName.trimmedDescription) {
                        inherited.append(attribute.trimmedDescription)
                    } else if attribute.arguments != nil {
                        hasTraits = true
                    }
                }
                return .visitChildren
            }
        }
        return hasTraits ? nil : inherited
    }

    private func testingSuiteReadsHost(_ merge: `Testing Suite Merge`, index: Lint.Source.Index) -> Swift::Bool {
        var inherited: Swift::Set<Swift::String> = []
        for owner in merge.hosts.flatMap(testingPrefixes).map({ $0.joined(separator: ".") }) {
            inherited.formUnion([index.members[owner]].compactMap(\.self).joined())
            for type in index.kinds.keys where type.hasPrefix(owner + ".") {
                inherited.formUnion(type.dropFirst(owner.count + 1).split(separator: ".").prefix(1).map(Swift::String.init))
            }
        }
        return merge.members.contains { member in
            let isRead = Lint.Syntax.contains(
                DeclReferenceExprSyntax.self,
                in: member,
                where: { reference in
                    reference.parent?.as(MemberAccessExprSyntax.self)?.declName.id != reference.id
                        && inherited.contains(reference.baseName.text)
                }
            )
            return isRead || Lint.Syntax.contains(IdentifierTypeSyntax.self, in: member, where: { inherited.contains($0.name.text) })
        }
    }

    private func testingSuiteIsNamedElsewhere(
        _ merge: `Testing Suite Merge`,
        name: Swift::String,
        test: Manifest.Test,
        source: borrowing Lint.Source.Parsed
    ) -> Swift::Bool {
        guard let root = Lint.Rule.Scope.File.root(of: source), let folder = Path::Path(checking: root + "/" + test.base)
        else { return false }
        let own = root + "/" + ManifestPackageSources.relative(source)
        var names: Swift::Set<Swift::String> = ["`\(name)`"]
        for path in merge.dissolved where !merge.dissolved.contains(Swift::Array(path.dropLast())) {
            names.insert(path.map { $0.contains(" ") ? "`\($0)`" : $0 }.joined(separator: "."))
        }
        return manifestSwiftFiles(under: File.Directory(folder)).contains { path, text in
            path != own && names.contains(where: text.contains)
        }
    }
#endif
