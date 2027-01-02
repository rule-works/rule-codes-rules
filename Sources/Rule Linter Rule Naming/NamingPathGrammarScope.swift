#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `path name grammar` = Lint.Rule.`path name grammar`(words: [])

        public static func `path name grammar`(
            words known: Swift::Set<Swift::String>,
            title: Swift::String? = nil,
            publication: [Swift::String] = []
        ) -> Lint.Rule {
            namingPathGrammarRule(words: .init(known: known, title: title, publication: publication), scope: .directoriesAndFiles)
        }

        public static let `path name grammar of directories` = namingPathGrammarRule(words: [], scope: .directories)
    }

    private enum NamingPathGrammarScope {
        case directoriesAndFiles
        case directories
    }

    private func namingPathGrammarRule(
        words: Naming.Words,
        scope: NamingPathGrammarScope
    ) -> Lint.Rule {
        let definition = Lint.Definition.`path name grammar`(files: scope == .directoriesAndFiles)
        return Lint.Rule(
            definition,
            repair: { source in namingPathGrammarRepair(source, words: words.located(at: source.path), scope: scope) },
            sites: { source in
                namingPathGrammarSites(
                    path: source.address,
                    tree: source.tree,
                    files: Swift::Array(source.index.imports.keys),
                    types: source.index.kinds,
                    words: words.located(at: source.address),
                    scope: scope
                )
            }
        )
    }

    internal func namingPathGrammarCompoundSegments(
        basename: Swift::String,
        paths: Swift::Set<Swift::String>,
        words: Naming.Words,
        files: [Path::Path],
        types: [Swift::String: Swift::Set<Lint.Source.Index.Kind>]
    ) -> [Swift::String] {
        let all = basename.split(separator: ".").map(Swift::String.init)
        let segments = paths.contains(basename) ? all.dropLast() : all[...]
        let extended = Swift::Set(paths.flatMap { $0.split(separator: ".").dropLast().map(Swift::String.init) })
        let compounds = zip([""] + segments, segments).compactMap { previous, segment in
            previous != "Swift" && namingWordIsCompound(segment, words: words) ? segment : nil
        }.filter { words.publication.isEmpty || !extended.contains($0) || types[$0] == nil }
        guard compounds.contains(where: extended.contains) else { return compounds }
        let titles = Swift::Set(files.flatMap { words.titles(spelledByTargetAt: $0) })
        return compounds.filter { !extended.contains($0) || !titles.contains($0.lowercased()) }
    }

    private func namingPathGrammarRepair(
        _ source: borrowing Lint.Source.Parsed,
        words: Naming.Words,
        scope: NamingPathGrammarScope
    ) -> Lint.Rule.Repair.Proposal {
        let path = source.path.portable
        guard scope == .directoriesAndFiles, let file = Naming.File(source.path) else { return .unchanged }
        let collector = `Naming Path Grammar Primary Type Collector`(in: source.tree)
        let files = Swift::Array(source.index.imports.keys)
        guard collector.paths.count == 1, let declared = collector.paths.first,
            declared != file.stem, !declared.contains(where: { $0 == "/" || $0.isWhitespace }),
            !namingPathGrammarCompoundSegments(
                basename: file.stem,
                paths: collector.paths,
                words: words,
                files: files,
                types: source.index.kinds
            ).isEmpty,
            namingPathGrammarCompoundSegments(
                basename: declared,
                paths: collector.paths,
                words: words,
                files: files,
                types: source.index.kinds
            ).isEmpty
        else { return .unchanged }

        let target = path.dropLast((file.name + ".swift").count) + declared + file.suffix + ".swift"
        let folded = target.lowercased()
        let module = folded.split(separator: "/")
        for other in files.map(\.portable) where other != path {
            let candidate = other.lowercased()
            if candidate == folded { return .unchanged }
            let components = candidate.split(separator: "/")
            if components.prefix(2).elementsEqual(module.prefix(2)), components.last == module.last { return .unchanged }
        }
        do throws(Path::Path.Error) {
            return .edits([.move(from: source.path, to: try Path::Path(validating: Swift::String(target)))])
        } catch {
            return .unchanged
        }
    }

    internal func namingPathGrammarDirectoryIsExempt(_ segment: Swift::String) -> Swift::Bool {
        segment.hasSuffix(".docc") || segment == ".snapshots"
    }

    internal func namingPathGrammarSnapshotDirectoryIsInvalid(
        _ segment: Swift::String
    ) -> Swift::Bool {
        guard segment != ".snapshots" else { return false }
        return segment.filter(\.isLetter).lowercased() == "snapshots"
    }

    internal func namingPathGrammarCompoundWords(
        in segment: Swift::String,
        words: Naming.Words
    ) -> [Swift::String] {
        segment.split(separator: " ").map(Swift::String.init).filter { namingWordIsCompound($0, words: words) }
    }

    private func namingPathGrammarNamesSourceFile(
        test stem: Swift::String,
        among files: [Path::Path]
    ) -> Swift::Bool {
        guard stem.hasSuffix(" Tests") else { return false }
        let name = "/" + stem.dropLast(" Tests".count) + ".swift"
        return files.map(\.portable).contains { file in
            guard file.hasSuffix(name) else { return false }
            let folders = file.split(separator: "/")
            return folders.contains("Sources") || zip(folders, folders.dropFirst()).contains { $0 == "Tests" && $1 == "Support" }
        }
    }

    private func namingPathGrammarSites(
        path: Path::Path,
        tree: SourceFileSyntax,
        files: [Path::Path],
        types: [Swift::String: Swift::Set<Lint.Source.Index.Kind>],
        words: Naming.Words,
        scope: NamingPathGrammarScope
    ) -> [Lint.Rule.Site] {
        guard let file = Naming.File(path) else { return [] }
        var sites: [Lint.Rule.Site] = []
        func emit(_ name: Swift::String, _ values: [Swift::String: Swift::String]) {
            let site = Lint.Rule.Site(at: AbsolutePosition(utf8Offset: 0), case: name, values)
            guard !sites.contains(site) else { return }
            sites.append(site)
        }

        for segment in file.directories {
            if namingPathGrammarSnapshotDirectoryIsInvalid(segment) {
                emit("snapshot directory", ["segment": segment])
                continue
            }
            guard !namingPathGrammarDirectoryIsExempt(segment) else { continue }
            let compounds = namingPathGrammarCompoundWords(in: segment, words: words)
            if !compounds.isEmpty {
                emit(
                    "directory",
                    [
                        "segment": segment,
                        "noun": "word\(compounds.count == 1 ? "" : "s")",
                        "words": compounds.map { "'\($0)'" }.joined(separator: ", "),
                    ]
                )
            }
        }

        guard scope == .directoriesAndFiles, !file.isTest || !namingPathGrammarNamesSourceFile(test: file.name, among: files) else {
            return sites
        }
        let paths = `Naming Path Grammar Primary Type Collector`(in: tree).paths
        guard !paths.isEmpty else { return sites }
        for segment in namingPathGrammarCompoundSegments(basename: file.stem, paths: paths, words: words, files: files, types: types) {
            emit("file name", ["segment": segment, "basename": file.name])
        }
        return sites
    }
#endif
