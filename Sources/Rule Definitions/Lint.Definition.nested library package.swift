#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `nested library package`: Self {
            Self(
                Rule(
                    "nested library package",
                    statement: "a library is one package; only a product's repository holds nested packages, its leaves.",
                    reason: nil,
                    basis: .judgement("R3"),
                    fix: nil,
                    check: .detector(
                        sees: "the folders of the repository that hold a nested package; a folder under `Tests` is passed over",
                        repair: .cheap
                    )
                ),
                applies: .rootManifest,
                examples: [
                    .breach(
                        "beside the root",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                packages: ["Benchmarks", "Tests/Fixtures/Valid"]
                            )
                        ),
                        "let package = Package(name: \"buffer\")"
                    ),
                    .passes(
                        "fixtures under Tests",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                packages: ["Tests/Fixtures/Valid", "Tests/Buffer Tests/Fixtures/Empty"]
                            )
                        ),
                        "let package = Package(name: \"buffer\")"
                    ),
                    .outside(
                        "a nested manifest",
                        at: "Benchmarks/Package.swift",
                        "let package = Package(name: \"Benchmarks\")"
                    ),
                ]
            )
        }
    }
#endif
