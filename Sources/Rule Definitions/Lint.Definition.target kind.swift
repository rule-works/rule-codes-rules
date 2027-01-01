#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `target kind`: Self {
            let statement =
                "A library package holds library targets and their tests, plus only: a C target named `… Shims` with no logic; "
                + "a dynamic library product where the mechanism needs one; an executable target as a test fixture that no "
                + "product vends; and the package's own command over its types, as an executable target with its product, behind "
                + "a trait that carries every dependency only the command uses."
            return Self(
                Rule(
                    "target kind",
                    statement: statement,
                    reason: nil,
                    basis: .judgement("I6"),
                    fix: nil,
                    cases: [
                        .init(
                            "dynamic library",
                            "\(statement) `‹name›` is a dynamic library. Where the mechanism needs one, state the reason among the README's "
                                + "laws and suppress this finding with it; otherwise drop `type: .dynamic`."
                        ),
                        .init(
                            "executable product",
                            "\(statement) The product `‹name›` vends an executable that is not such a command. Put a command behind a "
                                + "trait: give every dependency only it uses, and at least one of its target's dependencies, "
                                + "`condition: .when(traits: […])`. Keep a fixture executable without a product."
                        ),
                    ],
                    check: .detector(
                        sees: "the targets and products of a library package's manifest; a tool package, and a package that depends on the "
                            + "one at `..`, are passed over",
                        repair: .cheap
                    )
                ),
                applies: .manifest,
                examples: [
                    .breach(
                        "c target not named shims",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner\", targets: [\"Owner\"])], targets: ["
                            + ".target(name: \"Owner\", dependencies: [\"COwner\"]), "
                            + ".target(name: \"COwner\", publicHeadersPath: \"include\")])"
                    ),
                    .breach(
                        "dynamic library product",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner\", type: .dynamic, targets: [\"Owner\"])], targets: ["
                            + ".target(name: \"Owner\")])"
                    ),
                    .breach(
                        "vended executable",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                            + ".executable(name: \"owner\", targets: [\"Owner Tool\"])], targets: ["
                            + ".target(name: \"Owner\"), .executableTarget(name: \"Owner Tool\", dependencies: [\"Owner\"])])"
                    ),
                    .breach(
                        "command dependency outside the trait",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                            + ".executable(name: \"owner\", targets: [\"Owner CLI\"])], traits: [\"Command\"], targets: ["
                            + ".target(name: \"Owner\"), .executableTarget(name: \"Owner CLI\", dependencies: ["
                            + ".target(name: \"Owner\", condition: .when(traits: [\"Command\"])), "
                            + ".product(name: \"ArgumentParser\", package: \"swift-argument-parser\")])])"
                    ),
                    .breach(
                        "vended fixture",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                            + ".executable(name: \"fixture\", targets: [\"Owner Fixture\"])], traits: [\"Command\"], targets: ["
                            + ".target(name: \"Owner\"), .executableTarget(name: \"Owner Fixture\", dependencies: ["
                            + ".target(name: \"Owner\", condition: .when(traits: [\"Command\"]))])])"
                    ),
                    .passes(
                        "command behind a trait",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                            + ".executable(name: \"owner\", targets: [\"Owner CLI\"])], traits: [\"Command\"], targets: ["
                            + ".target(name: \"Owner\"), .executableTarget(name: \"Owner CLI\", dependencies: [\"Owner\", "
                            + ".product(name: \"ArgumentParser\", package: \"swift-argument-parser\", "
                            + "condition: .when(traits: [\"Command\"]))])])"
                    ),
                    .passes(
                        "shims and a fixture executable",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner\", targets: [\"Owner\"])], targets: ["
                            + ".target(name: \"Owner\", dependencies: [\"Owner Shims\"]), "
                            + ".target(name: \"Owner Shims\", publicHeadersPath: \"include\"), "
                            + ".executableTarget(name: \"Owner Fixture\"), "
                            + ".testTarget(name: \"Owner Tests\", dependencies: [\"Owner\", \"Owner Fixture\"])])"
                    ),
                    .outside(
                        "tool package",
                        at: "Package.swift",
                        "let package = Package(name: \"owner-tool\", products: ["
                            + ".executable(name: \"owner\", targets: [\"Owner Tool\"])], targets: ["
                            + ".executableTarget(name: \"Owner Tool\")])"
                    ),
                    .outside(
                        "product leaf",
                        at: "Package.swift",
                        "let package = Package(name: \"census-server\", products: ["
                            + ".library(name: \"Census Server\", targets: [\"Census Server\"]), "
                            + ".executable(name: \"census\", targets: [\"census-server\"])], dependencies: ["
                            + ".package(name: \"census\", path: \"..\")], targets: [.target(name: \"Census Server\"), "
                            + ".executableTarget(name: \"census-server\")])"
                    ),
                    .outside(
                        "outside manifest",
                        at: "Sources/Fixture/Fixture.swift",
                        "let product = Product.library(name: \"Owner\", type: .dynamic, targets: [\"Owner\"])"
                    ),
                ]
            )
        }
    }
#endif
