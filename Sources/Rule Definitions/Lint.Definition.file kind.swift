#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `file kind`: Self {
            Self(
                Rule(
                    "file kind",
                    statement: "a package's code is Swift: no script and no Makefile, and C, C++ or Objective-C only in a `… Shims` target.",
                    reason: nil,
                    basis: .judgement(nil),
                    fix: nil,
                    check: .detector(
                        sees: "the names of the files of the repository; hidden files, every file in a `Fixtures` or `fixtures` folder "
                            + "below `Tests`, C in a `… Shims` folder or under `Tests`, and the release script of a server or host are "
                            + "passed over",
                        repair: .cheap
                    )
                ),
                applies: .rootManifest,
                examples: [
                    .breach(
                        "scripts and stray c",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["Scripts/release.sh", "Makefile", "Sources/Buffer/buffer.c", "README.md"]
                            )
                        ),
                        count: 3,
                        "let package = Package(name: \"buffer\")"
                    ),
                    .passes(
                        "swift and shims",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["README.md", "Sources/Buffer Shims/include/shim.h", "Sources/Buffer Shims/shim.c"]
                            )
                        ),
                        "let package = Package(name: \"buffer\")"
                    ),
                    .passes(
                        "a vendor's sources kept as test data",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: [
                                    "Tests/Fixtures/vendor-python-sdk/client.py",
                                    "Tests/Buffer Tests/fixtures/build.sh",
                                    "Tests/Fixtures/Makefile",
                                ]
                            )
                        ),
                        "let package = Package(name: \"buffer\")"
                    ),
                    .breach(
                        "scripts in tests outside fixtures",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["Tests/Support/run.py", "Fixtures/run.py", "Sources/Fixtures/run.sh"]
                            )
                        ),
                        count: 3,
                        "let package = Package(name: \"buffer\")"
                    ),
                    .breach(
                        "release script of a server",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["delivery-server/release.sh", "delivery-app/release.sh"],
                                packages: ["delivery-server", "delivery-app"]
                            )
                        ),
                        "let package = Package(name: \"delivery\")"
                    ),
                    .passes(
                        "release script of a host",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["release.sh"]
                            )
                        ),
                        "let package = Package(name: \"rule-codes-host\")"
                    ),
                ]
            )
        }
    }
#endif
