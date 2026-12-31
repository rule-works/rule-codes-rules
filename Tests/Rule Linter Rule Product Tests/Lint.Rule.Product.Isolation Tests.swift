#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `product isolation Tests` {
            @Test
            func `default MainActor isolation for every target flags each target that is not a UI target`() {
                let findings = Lint.Rule.`product isolation`.findings(
                    """
                    let package = Package(
                        name: "census-app",
                        targets: [
                            .target(name: "Census SwiftUI"),
                            .target(name: "Census Mail"),
                            .testTarget(name: "Census SwiftUI Tests"),
                        ],
                        swiftLanguageModes: [.v6]
                    )
                    for target in package.targets {
                        target.swiftSettings = (target.swiftSettings ?? []) + [
                            .defaultIsolation(MainActor.self),
                            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
                            .enableUpcomingFeature("InferIsolatedConformances"),
                        ]
                    }
                    """,
                    at: "census-app/Package.swift"
                )
                #expect(findings.count == 1)
                #expect(findings.first?.message.contains("`Census Mail` is not an app leaf's UI target") == true)
            }

            @Test(arguments: [("enableUpcomingFeature", true), ("enableExperimentalFeature", true), ("define", false)])
            func `a feature is set as an upcoming or as an experimental one`(setting: Swift::String, isSet: Swift::Bool) {
                let findings = Lint.Rule.`product isolation`.findings(
                    """
                    let package = Package(
                        name: "census",
                        targets: [
                            .target(name: "Census", swiftSettings: [
                                .\(setting)("NonisolatedNonsendingByDefault"),
                                .\(setting)("InferIsolatedConformances"),
                            ]),
                        ],
                        swiftLanguageModes: [.v6]
                    )
                    """,
                    at: "Package.swift"
                )
                #expect(findings.isEmpty == isSet, "\(findings)")
            }

            @Test
            func `a feature set on one target only leaves the others missing it`() {
                let findings = Lint.Rule.`product isolation`.findings(
                    """
                    let package = Package(
                        name: "census",
                        targets: [
                            .target(name: "Census", swiftSettings: [
                                .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
                                .enableUpcomingFeature("InferIsolatedConformances"),
                            ]),
                            .target(name: "Census Words"),
                        ],
                        swiftLanguageModes: [.v6]
                    )
                    """,
                    at: "Package.swift"
                )
                #expect(findings.count == 1)
                #expect(findings.first?.message.contains("`Census Words` does not enable") == true)
            }

            @Test
            func `each target lacks the settings that no line gives it`() {
                let observation = Lint.Rule.`product isolation`.observation(
                    """
                    let package = Package(name: "census", targets: [
                     .target(name: "Census", swiftSettings: [.enableUpcomingFeature(name), .defaultIsolation(MainActor.self), .enableExperimentalFeature("InferIsolatedConformances")]),
                     .target(name: "Census App", swiftSettings: [.defaultIsolation(MainActor.self)]),
                     .executableTarget(name: "census", swiftSettings: [.enableUpcomingFeature("NonisolatedNonsendingByDefault")]),
                     .macro(name: "Census Macros"),
                     .testTarget(name: name, swiftSettings: []),
                     make()(),
                    ])
                    for target in others { target.swiftSettings = [.enableUpcomingFeature("NonisolatedNonsendingByDefault")] }
                    for target in package.targets where target.name == "Census" { target.swiftSettings = [.enableUpcomingFeature("InferIsolatedConformances")] }
                    """,
                    at: "Package.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "The package does not state `swiftLanguageModes: [.v6]`"),
                        (2, "`Census` is not an app leaf's UI target and is under default MainActor isolation"),
                        (2, "`Census` does not enable `NonisolatedNonsendingByDefault`"),
                        (3, "`Census App` is not an app leaf's UI target and is under default MainActor isolation"),
                        (3, "`Census App` does not enable `NonisolatedNonsendingByDefault` or `InferIsolatedConformances`"),
                        (4, "`census` does not enable `InferIsolatedConformances`"),
                    ]) == []
                )
            }

            @Test
            func `the main actor is allowed on the app of a leaf and its tests, and a loop over the targets counts`() {
                let observation = Lint.Rule.`product isolation`.observation(
                    """
                    let package = Package(name: "census-app", targets: [
                     .target(name: "Census App", swiftSettings: [.defaultIsolation(MainActor.self)]),
                     .testTarget(name: "Census App Tests", swiftSettings: [.defaultIsolation(MainActor.self)]),
                     .testTarget(name: "Tests", swiftSettings: [.defaultIsolation(MainActor.self)]),
                    ], swiftLanguageModes: [.v5])
                    for target in package.targets where ![.macro].contains(target.type) { target.swiftSettings = [.enableUpcomingFeature("NonisolatedNonsendingByDefault"), .enableUpcomingFeature("InferIsolatedConformances")] }
                    """,
                    at: "census-app/Package.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "The package does not state `swiftLanguageModes: [.v6]`"),
                        (4, "`Tests` is not an app leaf's UI target and is under default MainActor isolation"),
                    ]) == []
                )
            }

            @Test
            func `a manifest without a package lacks nothing`() {
                let observation = Lint.Rule.`product isolation`.observation(
                    """
                    let x = 1
                    """,
                    at: "Package.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(observation.findings.map(\.message) == [])
            }
        }
    }
#endif
