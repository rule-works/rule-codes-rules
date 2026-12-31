#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Architecture

    extension `Lint.Rule Tests` {
        @Suite
        struct `contract home Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`contract home Tests` {
        static let checkout = """
            extension Licensing.Checkout {
                public init(stripe client: Stripe.Client) {}
            }
            """

        static func manifest(name: Swift::String, target: Swift::String, dependencies: Swift::String) -> Swift::String {
            """
            let package = Package(
                name: "\(name)",
                dependencies: [
                    .package(url: "https://github.com/rule-codes/licensing", branch: "main"),
                    .package(url: "https://github.com/rule-interfaces/stripe", branch: "main"),
                    .package(url: "https://github.com/rule-interfaces/upstash", branch: "main"),
                ],
                targets: [.target(name: "\(target)", dependencies: [\(dependencies)])]
            )
            """
        }
    }

    extension `Lint.Rule Tests`.`contract home Tests`.Unit {
        @Test
        func `an initializer of a rule-codes contract over a vendor, in a product, is found`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": `Lint.Rule Tests`.`contract home Tests`.manifest(
                    name: "rule-codes-product",
                    target: "Rule Codes Checkout",
                    dependencies: ".product(name: \"Licensing\", package: \"licensing\"), .product(name: \"Stripe\", package: \"stripe\")"
                ),
                "Sources/Rule Codes Checkout/Checkout.swift": `Lint.Rule Tests`.`contract home Tests`.checkout,
            ])
            let findings = Lint.Rule.`contract home`.observe(fixture.parsed("Sources/Rule Codes Checkout/Checkout.swift"), .warning)
                .findings
            #expect(findings.count == 1)
            #expect(findings.first?.location.line == 2)
            #expect(findings.first?.message.contains("rule-interfaces/stripe") == true)
            #expect(findings.first?.message.contains("`licensing`") == true)
        }

        @Test
        func `a static factory that returns Self over a vendor is found`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": `Lint.Rule Tests`.`contract home Tests`.manifest(
                    name: "rule-codes-product",
                    target: "Rule Codes Checkout",
                    dependencies: ".product(name: \"Licensing\", package: \"licensing\"), .product(name: \"Stripe\", package: \"stripe\")"
                ),
                "Sources/Rule Codes Checkout/Checkout.swift": """
                extension Licensing.Checkout {
                    public static func stripe(_ client: Stripe.Client) -> Self { .init() }
                }
                """,
            ])
            let findings = Lint.Rule.`contract home`.observe(fixture.parsed("Sources/Rule Codes Checkout/Checkout.swift"), .warning)
                .findings
            #expect(findings.count == 1)
        }

        @Test
        func `the Stripe Licensing shape in the vendor's own package is clean`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": """
                let package = Package(
                    name: "stripe",
                    dependencies: [.package(url: "https://github.com/rule-codes/licensing", branch: "main")],
                    targets: [
                        .target(name: "Stripe"),
                        .target(
                            name: "Stripe Licensing",
                            dependencies: ["Stripe", .product(name: "Licensing", package: "licensing")]
                        ),
                    ]
                )
                """,
                "Sources/Stripe Licensing/Checkout.swift": `Lint.Rule Tests`.`contract home Tests`.checkout,
            ])
            let observation = Lint.Rule.`contract home`.observe(fixture.parsed("Sources/Stripe Licensing/Checkout.swift"), .warning)
            #expect(observation.findings.isEmpty)
            #expect(observation.applicability == .applicable)
        }

        @Test
        func `an answer to a contract of a rule-interfaces package over its own types is clean`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": `Lint.Rule Tests`.`contract home Tests`.manifest(
                    name: "delivery",
                    target: "Delivery QStash",
                    dependencies: ".product(name: \"Upstash\", package: \"upstash\")"
                ),
                "Sources/Delivery QStash/Delivery.QStash.swift": """
                extension Upstash.QStash.Publisher {
                    public init(delivery: Delivery.Queue) {}
                }
                """,
            ])
            let observation = Lint.Rule.`contract home`.observe(
                fixture.parsed("Sources/Delivery QStash/Delivery.QStash.swift"),
                .warning
            )
            #expect(observation.findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`contract home Tests`.`Edge Case` {
        @Test
        func `an initializer of a package's root value over a vendor's value is clean`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": `Lint.Rule Tests`.`contract home Tests`.manifest(
                    name: "rule-codes-product",
                    target: "Census Inventory",
                    dependencies: ".product(name: \"Licensing\", package: \"licensing\"), .product(name: \"Stripe\", package: \"stripe\")"
                ),
                "Sources/Census Inventory/JSON.swift": "extension Licensing {\n    public init(stripe client: Stripe.Client) {}\n}",
            ])
            let findings = Lint.Rule.`contract home`.observe(fixture.parsed("Sources/Census Inventory/JSON.swift"), .warning)
                .findings
            #expect(findings.isEmpty)
        }

        @Test
        func `an initializer of a rule-codes contract that names no vendor is clean`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": `Lint.Rule Tests`.`contract home Tests`.manifest(
                    name: "rule-codes-product",
                    target: "Rule Codes Checkout",
                    dependencies: ".product(name: \"Licensing\", package: \"licensing\"), .product(name: \"Stripe\", package: \"stripe\")"
                ),
                "Sources/Rule Codes Checkout/Checkout.swift": "extension Licensing.Checkout {\n    public init(plan: Plan) {}\n}",
            ])
            let findings = Lint.Rule.`contract home`.observe(fixture.parsed("Sources/Rule Codes Checkout/Checkout.swift"), .warning)
                .findings
            #expect(findings.isEmpty)
        }

        @Test
        func `a target that depends on no vendor package is clean`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": `Lint.Rule Tests`.`contract home Tests`.manifest(
                    name: "rule-codes-product",
                    target: "Rule Codes Checkout",
                    dependencies: ".product(name: \"Licensing\", package: \"licensing\")"
                ),
                "Sources/Rule Codes Checkout/Checkout.swift": `Lint.Rule Tests`.`contract home Tests`.checkout,
            ])
            let findings = Lint.Rule.`contract home`.observe(fixture.parsed("Sources/Rule Codes Checkout/Checkout.swift"), .warning)
                .findings
            #expect(findings.isEmpty)
        }

        @Test(arguments: [
            ("extension Licensing.Checkout { public static func make(_ c: Stripe.Client) -> Licensing.Checkout {} }", 1),
            ("extension Licensing.Checkout { public class func make(_ c: Stripe.Client) -> Self {} }", 1),
            ("extension Licensing.Checkout { public func make(_ c: Stripe.Client) -> Self {} }", 0),
            ("extension Licensing.Checkout { public static func make(_ c: Stripe.Client) -> Int {} }", 0),
            ("extension Licensing.Checkout { public static func make(_ c: Stripe.Client) {} }", 0),
            ("extension Licensing.Checkout { public static var made: Stripe.Client { get } }", 0),
            ("extension Licensing.Checkout { public init(note: String = \"stripe\") {} }", 0),
            ("extension Stripe.Client { public init(_ c: Licensing.Checkout) {} }", 0),
        ])
        func `only an initializer or a static factory of the contract that names the vendor is an answer`(source: Swift::String, count: Swift::Int) throws {
            let dependencies = ".product(name: \"Licensing\", package: \"licensing\"), .product(name: \"Stripe\", package: \"stripe\"), "
            let manifest = """
                let package = Package(
                    name: "p",
                    dependencies: [
                        .package(url: "https://github.com/rule-codes/licensing", branch: "main"),
                        .package(url: "https://github.com/rule-interfaces/stripe", branch: "main"),
                        .package(url: "https://github.com/apple/swift-log", branch: "main"),
                    ],
                    targets: [
                        .target(name: "Own"),
                        .target(name: "P", dependencies: ["Own", \(dependencies).product(name: "Logging", package: "swift-log")]),
                        .testTarget(name: "P Tests", dependencies: ["P", \(dependencies)]),
                    ]
                )
                """
            let fixture = try Lint.Source.Fixture(files: ["Package.swift": manifest, "Sources/P/A.swift": source, "Tests/P Tests/A.swift": source, "Other/A.swift": source])
            let rule = Lint.Rule.`contract home`
            #expect(rule.observe(fixture.parsed("Sources/P/A.swift"), .warning).findings.count == count)
            for file in ["Tests/P Tests/A.swift", "Other/A.swift"] {
                #expect(rule.observe(fixture.parsed(file), .warning).applicability == .inapplicable)
            }
        }

        @Test
        func `a product whose name is empty still answers under its package's name`() throws {
            let manifest = `Lint.Rule Tests`.`contract home Tests`.manifest(
                name: "p",
                target: "P",
                dependencies: ".product(name: \"\", package: \"licensing\"), .product(name: \"Stripe\", package: \"stripe\")"
            )
            let fixture = try Lint.Source.Fixture(files: ["Package.swift": manifest, "Sources/P/A.swift": `Lint.Rule Tests`.`contract home Tests`.checkout])
            #expect(Lint.Rule.`contract home`.observe(fixture.parsed("Sources/P/A.swift"), .warning).findings.count == 1)
        }
    }
#endif
