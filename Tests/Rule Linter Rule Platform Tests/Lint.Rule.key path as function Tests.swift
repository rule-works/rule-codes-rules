#if Command
    import Fleet
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Platform

    @Suite
    struct `Lint.Rule.key path as function Tests` {
        static let source = "func counts(_ rows: [[Int]]) -> [Int] { rows.map(\\.count) }"

        static func count(_ file: Swift::String, among files: [Swift::String: Swift::String], embedded: Fleet.Repository.Embedded?) throws -> Swift::Int {
            var files = files
            files[file] = files[file] ?? source
            let fixture = try Lint.Source.Fixture(files: files)
            let rule = Lint.Rule.`key path as function`(in: .init(kind: "composition", embedded: embedded))
            return rule.observe(fixture.parsed(file), .error).findings.count
        }

        static let manifest = """
            let package = Package(name: "owner", products: [
                .library(name: "Owner", targets: ["Owner"]), .library(name: "Owner Server", targets: ["Owner Server"]),
            ], targets: [
                .target(name: "Owner", dependencies: ["Owner Core"]), .target(name: "Owner Core"), .target(name: "Owner Server"),
                .target(name: "Owner Macros", dependencies: [.product(name: "SwiftSyntax", package: "swift-syntax")]),
            ])
            """

        static let files = [
            "Package.swift": manifest,
            "Sources/Owner/Owner.swift": source,
            "Sources/Owner Core/Core.swift": source,
            "Sources/Owner Server/Server.swift": source,
            "Sources/Owner Macros/Macros.swift": source,
        ]

        @Test func `a key path in a conversion by hand is left to that rule`() throws {
            let taken = Self.manifest.replacing("name: \"owner\",", with: "name: \"owner\", dependencies: [.package(url: \"https://github.com/rule-codes/byte\", branch: \"main\")],")
            let text = "func text(_ bytes: [Byte]) -> String { String(decoding: bytes.map(\\.bitPattern), as: UTF8.self) }"
            let file = "Sources/Owner/Owner.swift"
            #expect(try Self.count(file, among: ["Package.swift": taken, file: text], embedded: .every) == 0)
            #expect(try Self.count(file, among: ["Package.swift": Self.manifest, file: text], embedded: .every) == 1)
        }

        @Test(arguments: [
            ("Sources/Owner/Owner.swift", 1), ("Sources/Owner Core/Core.swift", 1), ("Sources/Owner Server/Server.swift", 1),
            ("Sources/Owner Macros/Macros.swift", 0),
        ])
        func `every library that Embedded Swift can build is judged`(file: Swift::String, expected: Swift::Int) throws {
            #expect(try Self.count(file, among: Self.files, embedded: .every) == expected)
        }

        @Test(arguments: [
            ("Sources/Owner/Owner.swift", 1), ("Sources/Owner Core/Core.swift", 1), ("Sources/Owner Server/Server.swift", 0),
        ])
        func `a named Embedded target is judged with the targets it takes`(file: Swift::String, expected: Swift::Int) throws {
            #expect(try Self.count(file, among: Self.files, embedded: .target("Owner")) == expected)
        }

        @Test(arguments: [
            ("Sources/Owner/Owner.swift", 1), ("Sources/Owner Core/Core.swift", 1), ("Sources/Owner Server/Server.swift", 0),
            ("owner-web/Sources/owner-web/main.swift", 1),
        ])
        func `what the web client takes is judged, and the web client`(file: Swift::String, expected: Swift::Int) throws {
            var files = Self.files
            files["owner-web/Package.swift"] = """
                let package = Package(name: "owner-web", dependencies: [.package(name: "owner", path: "..")], targets: [
                    .executableTarget(name: "owner-web", dependencies: [.product(name: "Owner", package: "owner")]),
                ])
                """
            #expect(try Self.count(file, among: files, embedded: nil) == expected)
        }

        @Test(arguments: [nil, .every, .target("HTTP")] as [Fleet.Repository.Embedded?])
        func `the rule's own controls hold however the repository is built`(embedded: Fleet.Repository.Embedded?) {
            let rule = Lint.Rule.`key path as function`(in: .init(kind: "standard", embedded: embedded))
            #expect(!rule.outcomes().isEmpty)
            for outcome in rule.outcomes() { #expect(outcome.holds, "\(outcome)") }
        }

        @Test
        func `a library never built for Embedded gets none`() throws {
            #expect(try Self.count("Sources/Owner/Owner.swift", among: Self.files, embedded: nil) == 0)
        }

        @Test
        func `the repair writes the closure`() throws {
            let source = "func f() { a.map(\\.count); b.contains(where: \\Row.kind.isOn); c.compactMap(\\.self); d.map(\\.[0]?.name) }"
            let tree = Lint.Source.parsed(from: source, file: "Sources/X/X.swift").tree
            let found = `Platform Key Path Function`.found(in: tree)
            #expect(
                `Platform Key Path Function`.repaired(tree, found: found)
                    == "func f() { a.map({ $0.count }); b.contains(where: { $0.kind.isOn }); c.compactMap({ $0 }); d.map({ $0[0]?.name }) }"
            )
        }
    }
#endif
