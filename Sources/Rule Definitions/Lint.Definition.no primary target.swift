#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `no primary target`: Self {
            let statement =
                "a library's root package has a regular target whose name claims the concept the package's name claims, and a "
                + "library product of that name."
            return Self(
                Rule(
                    "no primary target",
                    statement: statement,
                    reason: nil,
                    basis: .judgement("I4"),
                    fix: nil,
                    cases: [
                        .init(
                            "no target",
                            "\(statement) `‹package›` has no regular target named for it; its products are ‹products›. Name the target that "
                                + "holds what the package's name claims for the package, and give it the product."
                        )
                    ],
                    check: .detector(
                        sees: "the targets and products of a library's root manifest; a package with no library product, and one named for a "
                            + "module of the platform's SDK, are passed over, as is one whose products are areas of its name and whose "
                            + "namespace a product of another package of its publisher gives",
                        repair: .cheap
                    )
                ),
                applies: .all([.manifest, .atPackageRoot]),
                examples: [
                    .breach(
                        "product holds a target of another name",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner\", targets: [\"Owner Kernel\"])], targets: ["
                            + ".target(name: \"Owner Kernel\")])"
                    ),
                    .breach(
                        "primary target without a product",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner Glob\", targets: [\"Owner Glob\"])], targets: ["
                            + ".target(name: \"Owner\"), .target(name: \"Owner Glob\", dependencies: [\"Owner\"])])"
                    ),
                    .breach(
                        "only a macro product",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner Macro\", targets: [\"Owner Macro\"])], targets: ["
                            + ".target(name: \"Owner Macro\", dependencies: [\"Owner Macro Plugin\"]), "
                            + ".macro(name: \"Owner Macro Plugin\")])"
                    ),
                    .passes(
                        "primary product and target",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner\", targets: [\"Owner\"])], targets: [.target(name: \"Owner\")])"
                    ),
                    .outside(
                        "no library",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".executable(name: \"owner\", targets: [\"Owner CLI\"])], targets: ["
                            + ".executableTarget(name: \"Owner CLI\")])"
                    ),
                    .passes(
                        "a module of the platform's SDK",
                        at: "Package.swift",
                        "let package = Package(name: \"darwin\", products: ["
                            + ".library(name: \"Darwin Kernel\", targets: [\"Darwin Kernel\"])], targets: ["
                            + ".target(name: \"Darwin Kernel\")])"
                    ),
                    .passes(
                        "areas whose namespace another package gives",
                        at: "Package.swift",
                        "let package = Package(name: \"acme-selling-partner\", products: ["
                            + ".library(name: \"Acme Selling Partner Orders\", targets: [\"Acme Selling Partner Orders\"]), "
                            + ".library(name: \"Acme Selling Partner Feeds\", targets: [\"Acme Selling Partner Feeds\"])], targets: ["
                            + ".target(name: \"Acme Selling Partner Orders\", dependencies: ["
                            + ".product(name: \"Acme Login Selling Partner Failure\", package: \"acme-login\")]), "
                            + ".target(name: \"Acme Selling Partner Feeds\")])"
                    ),
                    .outside(
                        "nested package",
                        at: "Tests/Fixtures/Package.swift",
                        "let package = Package(name: \"fixture\", products: ["
                            + ".library(name: \"Fixture Kernel\", targets: [\"Fixture Kernel\"])], targets: ["
                            + ".target(name: \"Fixture Kernel\")])"
                    ),
                ]
            )
        }
    }
#endif
