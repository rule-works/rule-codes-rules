#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `intents store`: Self {
            Self(
                Rule(
                    "intents store",
                    statement: "an `Intents` target reaches the store through the core's client contracts, as a feature does, never through a "
                        + "`Store`, `SQL` or `Schema` target.",
                    reason: nil,
                    basis: .judgement("N5"),
                    fix: nil,
                    check: .detector(
                        sees: "the dependencies of each `Intents` target of a manifest whose name ends in `Store`, `SQL` or `Schema`",
                        repair: .cheap
                    )
                ),
                applies: .packageFile,
                examples: [
                    .breach(
                        "store and sql",
                        at: "census-app/Package.swift",
                        count: 2,
                        #"""
                        let package = Package(name: "census-app", dependencies: [.package(name: "census", path: "..")], targets: [
                            .target(name: "Census Intents", dependencies: [
                                .product(name: "Census Store", package: "census"), .product(name: "Census SQL", package: "census"),
                                .product(name: "Census", package: "census"),
                            ]),
                        ])
                        """#
                    ),
                    .passes(
                        "contracts only",
                        at: "census-app/Package.swift",
                        #"""
                        let package = Package(name: "census-app", dependencies: [.package(name: "census", path: "..")], targets: [
                            .target(name: "Census Intents", dependencies: [
                                .product(name: "Census", package: "census"), .product(name: "Census Feature", package: "census"),
                            ]),
                            .target(name: "Census App", dependencies: [.product(name: "Census Store", package: "census")]),
                        ])
                        """#
                    ),
                ]
            )
        }
    }
#endif
