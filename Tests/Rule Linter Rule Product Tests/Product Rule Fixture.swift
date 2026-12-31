#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support

    extension Lint.Rule {
        func findings(_ source: Swift::String, at path: Swift::String) -> [Diagnostic.Record] {
            observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(path)), .warning).findings
        }

        func observation(_ source: Swift::String, at path: Swift::String, named file: Swift::String? = nil) -> Lint.Rule.Observation {
            observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file ?? path), path: Path::Path(stringLiteral: path)), .warning)
        }

        func observation(
            _ source: Swift::String,
            at path: Swift::String,
            in leaf: Swift::String = "",
            beside files: [Swift::String: Swift::String]
        ) throws -> Lint.Rule.Observation {
            let place = leaf.isEmpty ? path : leaf + "/" + path
            let fixture = try Lint.Source.Fixture(files: files.merging([place: source]) { $1 })
            return observe(
                Lint.Source.parsed(from: source, file: Lint.Source.Name(fixture.root + "/" + place), path: Path::Path(stringLiteral: path)),
                .warning
            )
        }
    }

    extension [Diagnostic.Record] {
        func differing(from expected: [(line: Text.Line.Number, says: Swift::String)]) -> [Swift::String] {
            let missing = expected.dropFirst(count).map { "missing: \($0.line) \($0.says)" }
            let extra = dropFirst(expected.count).map { "extra: \($0.location.line) \($0.message)" }
            let other = zip(self, expected).compactMap { found, expected in
                found.location.line == expected.line && found.message.contains(expected.says)
                    ? nil : "\(found.location.line) \(found.message) is not \(expected.line) \(expected.says)"
            }
            return other + missing + extra
        }
    }
#endif
