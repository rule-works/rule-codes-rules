#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `default isolation`: Self {
            Self(
                Rule(
                    "default isolation",
                    statement: "`.defaultIsolation(MainActor.self)` makes every declaration of a library `@MainActor` and pins every consumer "
                        + "to the main actor.",
                    reason: "Keep the library nonisolated and let the caller's isolation flow through `nonisolated(nonsending)`; set it "
                        + "only on a test target.",
                    basis: .judgement(nil),
                    fix: nil,
                    check: .detector(
                        sees: "each `.defaultIsolation(MainActor.self)` of a manifest; one that only test, executable or plugin targets can "
                            + "take is passed over",
                        repair: .cheap
                    )
                ),
                applies: .manifest,
                examples: [
                    .breach(
                        "library target",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", targets: ["
                            + ".target(name: \"X\", swiftSettings: [.defaultIsolation(MainActor.self)])])"
                    ),
                    .passes(
                        "test target",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", targets: ["
                            + ".testTarget(name: \"X Tests\", swiftSettings: [.defaultIsolation(MainActor.self)])])"
                    ),
                    .outside(
                        "outside manifest",
                        at: "Sources/Fixture/Fixture.swift",
                        "let settings: [SwiftSetting] = [.defaultIsolation(MainActor.self)]"
                    ),
                ]
            )
        }
    }
#endif
