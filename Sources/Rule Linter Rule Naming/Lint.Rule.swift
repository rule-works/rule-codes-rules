#if Command
    public import Lint
    public import Lint_Place
    internal import SwiftSyntax

    extension Lint.Rule {
        public var `sparing C mirrors`: Lint.Rule {
            sparing { source in Naming.Mirror.spans(in: source.tree, converter: source.converter) }
        }

        public var `sparing C arguments`: Lint.Rule {
            sparing { source in Naming.Boundary.spans(in: source.tree, converter: source.converter) }
        }

        public var `sparing witnesses`: Lint.Rule {
            sparing { source in Naming.Witness.spans(in: source) }
        }

        public var `skipping deprecated`: Lint.Rule {
            sparing { source in Naming.Deprecated.spans(in: source.tree, converter: source.converter) }
        }

        internal func sparing(
            _ spans: @escaping @Sendable (borrowing Lint.Source.Parsed) -> [(start: SourceLocation, end: SourceLocation)]
        ) -> Lint.Rule {
            Lint.Rule(
                id: id,
                default: severity.default,
                suppression: suppression,
                definition: definition,
                controls: controls,
                observe: { (source: borrowing Lint.Source.Parsed, severity) in
                    let observation = self.observe(source, severity)
                    guard !observation.findings.isEmpty else { return observation }
                    let found = spans(source)
                    guard !found.isEmpty else { return observation }
                    let file = source.file
                    let bounds = found.map { span in
                        (start: Self.location(span.start, in: file).position, end: Self.location(span.end, in: file).position)
                    }
                    let kept = observation.findings.filter { finding in
                        let position = finding.location.position
                        return !bounds.contains { $0.start <= position && position < $0.end }
                    }
                    return Lint.Rule.Observation(
                        findings: kept,
                        coverage: observation.coverage,
                        applicability: observation.applicability
                    )
                },
                repair: repair
            )
        }

        private static func location(_ place: SourceLocation, in file: Source.File) -> Source.Location {
            Source.Location(
                fileID: file.name.id,
                line: Text.Line.Number(UInt(clamping: place.line)),
                column: Text.Line.Column(_unchecked: Cardinal(UInt(clamping: place.column)))
            )
        }
    }
#endif
