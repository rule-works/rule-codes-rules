#if Command
    internal import Lint
    internal import Lint_Place

    extension Lint.Rule {
        internal func inapplicable(where place: Swift.String) -> Lint.Rule {
            Lint.Rule(
                id: id,
                default: severity.default,
                suppression: suppression,
                controls: controls.prefix(1).map { control in
                    .init(
                        id: "\(id.underlying) \(place)",
                        source: control.source,
                        path: control.path,
                        expectation: .clean,
                        applicability: .inapplicable
                    )
                },
                observe: { _, _ in
                    Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
                },
                repair: { _ in .unchanged }
            )
        }
    }
#endif
