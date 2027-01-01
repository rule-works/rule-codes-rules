#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `markdown file`: Self {
            Self(
                Rule(
                    "markdown file",
                    statement: "A repository's prose is one README.md per package, the root's and each nested package's; besides it only "
                        + "LICENSE.md, LICENSE-COMMERCIAL.md and NOTICE.md beside each README.md, a vendor's LICENSE.md and NOTICE.md "
                        + "below a folder named `Generated`, DocC catalogs and test fixtures.",
                    reason: "Fold what is still true into a README.md, a type, a test or an issue, and delete the file.",
                    basis: .judgement(nil),
                    fix: nil,
                    check: .detector(
                        sees: "the Markdown documents of the repository; the admitted names in each package, a vendor's licence and notice "
                            + "below a `Generated` folder, DocC catalogs and test fixtures are passed over",
                        repair: .cheap
                    )
                ),
                applies: .rootManifest,
                examples: [
                    .passes(
                        "readme only",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["README.md"]
                            )
                        ),
                        "let package = Package(name: \"Fixture\")"
                    ),
                    .breach(
                        "others",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["README.md", "Docs/Diagnostics.md", "CLAUDE.md", "CHANGELOG.md", "Sources/Core/README.md"]
                            )
                        ),
                        count: 4,
                        "let package = Package(name: \"Fixture\")"
                    ),
                    .passes(
                        "admitted",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: [
                                    "README.md", "LICENSE.md", "LICENSE-COMMERCIAL.md", "NOTICE.md", "Sources/Core/Core.docc/Core.md",
                                    "Tests/Core Tests/Fixtures/valid/MANIFEST.md", "example-app/README.md",
                                    "example-app/Tests/App Tests/Fixtures/page.md",
                                ],
                                packages: ["example-app"]
                            )
                        ),
                        "let package = Package(name: \"Fixture\")"
                    ),
                    .passes(
                        "vendor licence of generated code",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: [
                                    "README.md", "Sources/Vendor/Generated/LICENSE.md", "Sources/Vendor/Generated/Types/NOTICE.md",
                                ]
                            )
                        ),
                        "let package = Package(name: \"Fixture\")"
                    ),
                    .breach(
                        "other prose of generated code",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: [
                                    "README.md", "Sources/Vendor/Generated/README.md", "Sources/Vendor/Generated/NOTES.md",
                                    "Sources/Vendor/Generated/LICENSE-COMMERCIAL.md",
                                ]
                            )
                        ),
                        count: 3,
                        "let package = Package(name: \"Fixture\")"
                    ),
                    .breach(
                        "nested package licences",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: [
                                    "README.md", "LICENSE.md", "example-server/README.md", "example-server/LICENSE.md",
                                    "example-server/LICENSE-COMMERCIAL.md", "example-server/NOTICE.md", "Docs/LICENSE.md",
                                ],
                                packages: ["example-server"]
                            )
                        ),
                        "let package = Package(name: \"Fixture\")"
                    ),
                    .breach(
                        "nested package",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["README.md", "example-app/README.md", "example-app/Notes.md", "example-film/README.md"],
                                packages: ["example-app"]
                            )
                        ),
                        count: 2,
                        "let package = Package(name: \"Fixture\")"
                    ),
                    .outside(
                        "source",
                        at: Lint.Place(
                            "Sources/Core/Value.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["Docs/Diagnostics.md"]
                            )
                        ),
                        "struct Value {}"
                    ),
                    .outside(
                        "nested manifest",
                        at: Lint.Place(
                            "Runner/Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["Runner/Notes.md"]
                            )
                        ),
                        "let package = Package(name: \"Runner\")"
                    ),
                ]
            )
        }
    }
#endif
