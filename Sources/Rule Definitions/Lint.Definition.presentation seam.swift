#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `presentation seam`: Self {
            Self(
                Rule(
                    "presentation seam",
                    statement: "A Feature, SwiftUI, Command or MCP target, an executable and a host reach the database through the core's "
                        + "contracts, and only the composition (`X App`, `X Server`) plugs the store in.",
                    reason: nil,
                    basis: .judgement("L1"),
                    fix: "call the contract, and move the code that needs the module into `X Store` or the composition. An import inside "
                        + "`#if DEBUG` is allowed for fixtures.",
                    check: .detector(
                        sees: "the imports of a storage module in the files of presentation targets, executables and `Hosts/`, passing over "
                            + "an import inside `#if DEBUG`",
                        repair: .cheap
                    )
                ),
                applies: .packageFile,
                examples: [
                    .breach(
                        "the database in a Feature target",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Orchard Feature/Organizer.swift": "import Orchard_SQL\nimport Orchard_Schema\nimport SQLite"
                            ])
                        ),
                        count: 3,
                        #"let package = Package(name: "orchard", targets: [.target(name: "Orchard Feature")])"#
                    ),
                    .breach(
                        "the database in an executable named by its product",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(files: ["Sources/Lector Tool/main.swift": "import SQL"])
                        ),
                        #"let package = Package(name: "lector", products: [.executable(name: "lector", targets: ["Lector Tool"])], targets: "#
                            + #"[.target(name: "Lector Tool")])"#
                    ),
                    .breach(
                        "the database in a host",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(files: ["Hosts/Share/ShareViewController.swift": "import Noticeboard_SQLite"])
                        ),
                        #"let package = Package(name: "noticeboard", targets: [.target(name: "Noticeboard")])"#
                    ),
                    .breach(
                        "the database in a host of a leaf nested in the repository",
                        at: Lint.Place(
                            "noticeboard-app/Package.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "noticeboard-app/Hosts/Share/ShareViewController.swift": "import Noticeboard_SQLite",
                                "noticeboard-app/Sources/Noticeboard SwiftUI/Inbox.swift": "import Noticeboard_Store",
                                "Sources/Noticeboard SwiftUI/Inbox.swift": "import Noticeboard_Store",
                            ])
                        ),
                        count: 2,
                        #"let package = Package(name: "noticeboard-app", targets: [.target(name: "Noticeboard SwiftUI")])"#
                    ),
                    .passes(
                        "a DEBUG fixture and a command's schema",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Trailmark Command/Fixture.swift": "#if DEBUG\nimport Trailmark_Store\n#endif",
                                "Sources/Trailmark Command/Command.swift": "import Command_Schema\nimport Trailmark",
                                "Sources/Trailmark App/Composition.swift": "import Trailmark_Store\nimport SQLite",
                            ])
                        ),
                        #"let package = Package(name: "trailmark", targets: [.target(name: "Trailmark Command"), .target(name: "Trailmark "#
                            + #"App")])"#
                    ),
                    .outside(
                        "outside the manifest",
                        at: "Hosts/Share/ShareViewController.swift",
                        "import SQLite"
                    ),
                ]
            )
        }
    }
#endif
