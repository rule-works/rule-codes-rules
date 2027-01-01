#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `key path as function`: Self {
            .`key path as function`(built: nil)
        }

        public static func `key path as function`(built target: Swift::String?) -> Self {
            let atom = Lint.Place.Repository("swift-package", kind: "atom")
            let standard = Lint.Place.Repository("acme-1", kind: "standard")
            let source = Lint.Place(stringLiteral: "/workspace/swift-package/Sources/\(target ?? "Owner")/Count.swift").path
            let count = "func counts(_ rows: [[Int]]) -> [Int] { rows.map(\\.count) }"
            var examples: [Example] = [
                .breach("a mapped count", at: Lint.Place(source, in: atom), count),
                .breach(
                    "a labelled predicate and an identity",
                    at: Lint.Place(source, in: atom),
                    count: 2,
                    "func any(_ rows: [Bool?]) -> Bool { rows.compactMap(\\.self).contains(where: \\.description.isEmpty) }"
                ),
                .passes("a closure", at: Lint.Place(source, in: atom), "func counts(_ rows: [[Int]]) -> [Int] { rows.map { $0.count } }"),
                .passes(
                    "a parameter of a key path type",
                    at: Lint.Place(source, in: atom),
                    "func view() { _ = ForEach(rows, id: \\.self) { $0 }; _ = rows.sorted(using: KeyPathComparator(\\.name)) }"
                ),
                .passes("code that Embedded leaves out", at: Lint.Place(source, in: atom), "#if !hasFeature(Embedded)\n\(count)\n#endif"),
            ]
            if target == nil {
                let place = Lint.Place("/workspace/acme-1/Sources/Owner/Count.swift", in: standard)
                examples.append(.outside("a package never built for Embedded", at: place, count))
            }
            return Self(
                Rule(
                    "key path as function",
                    statement: "a target that is built for Embedded Swift writes a closure where a function is expected, not a key path.",
                    reason: "Embedded Swift refuses the key path (\"cannot use key path in embedded Swift\"), and no build for the "
                        + "server's own platform shows it.",
                    basis: .judgement(nil),
                    fix: nil,
                    cases: [
                        .init(
                            "key path as function",
                            "Embedded Swift refuses `‹path›` where a function is expected; write `‹closure›`."
                        )
                    ],
                    check: .detector(
                        sees: "a key path given to a single-function parameter of the standard library's sequence operations, or bound "
                            + "to a written function type, in a target that census, an Embedded test program or a web client builds for "
                            + "Embedded; a key path given to any other parameter is passed over",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: examples
            )
        }
    }
#endif
