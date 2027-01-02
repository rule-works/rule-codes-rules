#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `package readme`: Self {
            .`package readme`(swept: false)
        }

        public static var `package readme beside the sweep`: Self {
            .`package readme`(swept: true)
        }

        public static func `package readme`(swept: Bool) -> Self {
            let examples: [Example]
            if swept {
                examples = [
                    .passes(
                        "none in the root, which the sweep writes",
                        at: Lint.Place("Package.swift", beside: Lint.Place.Surroundings(documents: [], packages: [])),
                        "let package = Package(name: \"census\")"
                    ),
                    .breach(
                        "missing in a leaf",
                        at: Lint.Place("Package.swift", beside: Lint.Place.Surroundings(documents: [], packages: ["census-server"])),
                        count: 1,
                        "let package = Package(name: \"census\")"
                    ),
                ]
            } else {
                examples = [
                    .breach(
                        "missing in the root and a leaf",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["census-server/README.md"],
                                packages: ["census-server", "census-app"]
                            )
                        ),
                        count: 2,
                        "let package = Package(name: \"census\")"
                    ),
                    .passes(
                        "in every package folder",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["README.md", "census-server/README.md"],
                                packages: ["census-server", "Tests/Fixtures/Valid"]
                            )
                        ),
                        "let package = Package(name: \"census\")"
                    ),
                    .outside(
                        "a nested manifest",
                        at: "census-server/Package.swift",
                        "let package = Package(name: \"census-server\")"
                    ),
                ]
            }
            return Self(
                Rule(
                    "package readme",
                    statement: "every package folder holds a `README.md`; the root's may be missing where the sweep writes it.",
                    reason: nil,
                    basis: .judgement("K1"),
                    fix: nil,
                    check: .detector(
                        sees: "the root and each nested package folder of the repository and the documents in them; a folder under `Tests` "
                            + "is passed over",
                        repair: .cheap
                    )
                ),
                applies: .rootManifest,
                examples: examples
            )
        }
    }
#endif
