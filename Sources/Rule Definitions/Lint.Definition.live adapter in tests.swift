#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `live adapter in tests`: Self {
            Self(
                Rule(
                    "live adapter in tests",
                    statement: "a test takes a live dependency only where that dependency is what it tests.",
                    reason: nil,
                    basis: .judgement("X12"),
                    fix: nil,
                    cases: [
                        .init(
                            "reached adapter",
                            "a test takes a live dependency only where that dependency is what it tests. `‹target›` reaches the live "
                                + "adapter `‹adapter›`, which uses ‹reason›: ‹path›. Let the target it tests take the contract that `‹adapter›` "
                                + "implements, and give the test a test value of it; `‹adapter› Tests` alone runs the adapter itself."
                        )
                    ],
                    check: .detector(
                        sees: "in a manifest, a test target that reaches through target dependencies a target that uses processes, "
                            + "the disk, the network or an Apple framework that is not only computing; the test target named for "
                            + "that adapter is passed over",
                        repair: .cheap
                    )
                ),
                applies: .manifestFile,
                examples: [
                    .breach(
                        "a feature test that reaches the disk",
                        at: "Package.swift",
                        "let package = Package(name: \"census\", targets: ["
                            + ".target(name: \"Census Disk\", dependencies: [.product(name: \"File System\", package: \"file-system\")]), "
                            + ".target(name: \"Census Feature\", dependencies: [\"Census Disk\"]), "
                            + ".testTarget(name: \"Census Feature Tests\", dependencies: [\"Census Feature\"])])"
                    ),
                    .passes(
                        "the adapter's own suite",
                        at: "Package.swift",
                        "let package = Package(name: \"census\", targets: ["
                            + ".target(name: \"Census Disk\", dependencies: [.product(name: \"File System\", package: \"file-system\")]), "
                            + ".testTarget(name: \"Census Disk Tests\", dependencies: [\"Census Disk\"])])"
                    ),
                ]
            )
        }
    }
#endif
