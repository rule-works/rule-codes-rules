#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Scope
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `unimported product Tests` {
            @Suite struct Integration {}
            @Suite struct Unit {}
        }
    }

    extension `Lint.Rule Tests`.`unimported product Tests` {
        static func findings(source: Swift::String, caller: Swift::String = "") throws -> Swift::Int {
            let folder = try Lint.Source.Fixture.temporary(prefix: "unimported-product-tests-")
            defer { Lint.Source.Fixture.remove(folder) }
            let manifest =
                "let package = Package(name: \"owner\", dependencies: ["
                + ".package(url: \"https://github.com/rule-codes/time\", branch: \"main\")], targets: ["
                + ".target(name: \"Owner\", dependencies: [.product(name: \"Time\", package: \"time\")])])"
            let dependency =
                "let package = Package(name: \"time\", products: [.library(name: \"Time\", targets: [\"Time\"])], "
                + "targets: [.target(name: \"Time\"), .target(name: \"Time Caller\")])"
            let checkout = folder + "/.build/checkouts/time"
            try Lint.Source.Fixture.write(manifest, to: folder + "/Package.swift")
            try Lint.Source.Fixture.write("public enum Owner {}", to: folder + "/Sources/Owner/Owner.swift")
            try Lint.Source.Fixture.write(dependency, to: checkout + "/Package.swift")
            try Lint.Source.Fixture.write(source, to: checkout + "/Sources/Time/Time.swift")
            try Lint.Source.Fixture.write(caller, to: checkout + "/Sources/Time Caller/Caller.swift")
            let parsed = Lint.Source.parsed(
                from: manifest,
                file: Lint.Source.Name(folder + "/Package.swift"),
                path: Path::Path(stringLiteral: "Package.swift")
            )
            return Lint.Rule.`unimported product`.observe(parsed, .warning).findings.count
        }
    }

    extension `Lint.Rule Tests`.`unimported product Tests` {
        static func findings(importing source: Swift::String) throws -> Swift::Int {
            let folder = try Lint.Source.Fixture.temporary(prefix: "unimported-product-tests-")
            defer { Lint.Source.Fixture.remove(folder) }
            let manifest =
                "let package = Package(name: \"3d-systems-stl\", dependencies: ["
                + ".package(url: \"https://github.com/rule-codes/3d-systems\", branch: \"main\")], targets: ["
                + ".target(name: \"3D Systems STL\", dependencies: [.product(name: \"3D Systems\", package: \"3d-systems\")])])"
            let dependency =
                "let package = Package(name: \"3d-systems\", products: [.library(name: \"3D Systems\", "
                + "targets: [\"3D Systems\"])], targets: [.target(name: \"3D Systems\")])"
            let checkout = folder + "/.build/checkouts/3d-systems"
            try Lint.Source.Fixture.write(manifest, to: folder + "/Package.swift")
            try Lint.Source.Fixture.write(source, to: folder + "/Sources/3D Systems STL/STL.swift")
            try Lint.Source.Fixture.write(dependency, to: checkout + "/Package.swift")
            try Lint.Source.Fixture.write("public enum STL {}", to: checkout + "/Sources/3D Systems/STL.swift")
            let parsed = Lint.Source.parsed(
                from: manifest,
                file: Lint.Source.Name(folder + "/Package.swift"),
                path: Path::Path(stringLiteral: "Package.swift")
            )
            return Lint.Rule.`unimported product`.observe(parsed, .warning).findings.count
        }
    }

    extension `Lint.Rule Tests`.`unimported product Tests` {
        static func findings(target file: Swift::String, text: Swift::String) throws -> Swift::Int {
            let folder = try Lint.Source.Fixture.temporary(prefix: "unimported-product-tests-")
            defer { Lint.Source.Fixture.remove(folder) }
            let manifest =
                "let package = Package(name: \"owner\", dependencies: ["
                + ".package(url: \"https://github.com/rule-codes/clock\", branch: \"main\")], targets: ["
                + ".target(name: \"Owner\", dependencies: [.product(name: \"Clock Hook\", package: \"clock\")])])"
            try Lint.Source.Fixture.write(manifest, to: folder + "/Package.swift")
            try Lint.Source.Fixture.write(text, to: folder + "/Sources/Owner/" + file)
            let parsed = Lint.Source.parsed(
                from: manifest,
                file: Lint.Source.Name(folder + "/Package.swift"),
                path: Path::Path(stringLiteral: "Package.swift")
            )
            return Lint.Rule.`unimported product`.observe(parsed, .warning).findings.count
        }
    }

    extension `Lint.Rule Tests`.`unimported product Tests`.Unit {
        @Test
        func `a target with no Swift source takes its products by include`() throws {
            let count = try `Lint.Rule Tests`.`unimported product Tests`.findings(target: "shims.c", text: "#include <hook.h>")
            #expect(count == 0)
        }

        @Test
        func `a product whose library file a source names is loaded at run time`() throws {
            let loaded = try `Lint.Rule Tests`.`unimported product Tests`.findings(
                target: "Owner.swift",
                text: "let library = \"libClock Hook.dylib\""
            )
            #expect(loaded == 0)
            let named = try `Lint.Rule Tests`.`unimported product Tests`.findings(
                target: "Owner.swift",
                text: "let title = \"Clock Hook\""
            )
            #expect(named == 1)
        }
    }

    extension `Lint.Rule Tests`.`unimported product Tests`.Unit {
        @Test
        func `a module whose target begins with a digit is imported under SwiftPM's name for it`() throws {
            #expect(try `Lint.Rule Tests`.`unimported product Tests`.findings(importing: "public import _D_Systems") == 0)
            #expect(try `Lint.Rule Tests`.`unimported product Tests`.findings(importing: "public enum Other {}") == 1)
        }

        @Test
        func `a product no source imports is found`() throws {
            let count = try `Lint.Rule Tests`.`unimported product Tests`.findings(source: "public struct Time {}")
            #expect(count == 1)
        }

        @Test
        func `a module that gives a function a fixed symbol name is linked without an import`() throws {
            let count = try `Lint.Rule Tests`.`unimported product Tests`.findings(source: "@c(time_now) func now() {}")
            #expect(count == 0)
        }

        @Test
        func `a module whose package looks up a mangled symbol of it is linked without an import`() throws {
            let count = try `Lint.Rule Tests`.`unimported product Tests`.findings(
                source: "public func now() {}",
                caller: "let symbol = \"$s4Time3nowyyF\""
            )
            #expect(count == 0)
        }
    }

    extension `Lint.Rule Tests`.`unimported product Tests`.Integration {
        @Test
        func `controls hold`() {
            let outcomes = Lint.Rule.`unimported product`.outcomes()
            #expect(outcomes.contains { $0.expected.count > 0 })
            for outcome in outcomes { #expect(outcome.holds, "\(outcome)") }
        }
    }

    extension `Lint.Rule Tests`.`unimported product Tests`.Unit {
        static func messages(_ files: [Swift::String: Swift::String]) throws -> [Swift::String] {
            let fixture = try Lint.Source.Fixture(files: files)
            return Lint.Rule.`unimported product`.observe(fixture.parsed("Package.swift"), .warning).findings.map(\.message)
        }

        static func manifest(_ targets: Swift::String) -> Swift::String {
            "let package = Package(name: \"owner\", dependencies: [.package(url: \"https://github.com/rule-codes/time\", branch: \"main\")], "
                + "targets: [\(targets)])"
        }

        @Test
        func `each target is read where its path or its kind puts it, and a product it names twice is found once`() throws {
            let product = ".product(name: \"Time\", package: \"time\")"
            let messages = try Self.messages([
                "Package.swift": Self.manifest(
                    ".target(name: \"Kit\", dependencies: [\(product), \(product)], path: \"Kit\"), "
                        + ".testTarget(name: \"Kit Tests\", dependencies: [\"Kit\", .target(name: \"Kit\"), \"Clock\"]), "
                        + ".target(name: \"Gone\", dependencies: [\(product)])"
                ),
                "Kit/Kit.swift": "import Foundation", "Tests/Kit Tests/Tests.swift": "import Testing",
            ])
            #expect(messages.count == 2)
            #expect(messages.first?.contains("`Time`") == true)
            #expect(messages.last?.contains("`Clock`") == true)
        }

        @Test
        func `a product that expands a macro is used without an import`() throws {
            let files = [
                "Package.swift": Self.manifest(".target(name: \"Kit\", dependencies: [.product(name: \"Time\", package: \"time\")])"),
                "Sources/Kit/Kit.swift": "",
                ".build/checkouts/time/Package.swift":
                    "let package = Package(name: \"time\", products: [.library(name: \"Time\", targets: [\"Time\"])], targets: [.macro(name: \"Time\")])",
            ]
            #expect(try Self.messages(files).isEmpty)
            for (name, count) in [("Time Macros", 0), ("Time Macro", 0), ("Time", 1)] {
                #expect(
                    try Self.messages([
                        "Package.swift": Self.manifest(".target(name: \"Kit\", dependencies: [.product(name: \"\(name)\", package: \"time\")])"),
                        "Sources/Kit/Kit.swift": "",
                    ]).count == count
                )
            }
        }

        @Test
        func `a manifest that is not on disk is judged by the imports the run read`() {
            let product = ".product(name: \"Time\", package: \"time\")"
            let manifest = Self.manifest(
                ".target(name: \"Kit\", dependencies: [\(product)]), .testTarget(name: \"Kit Tests\", dependencies: [\(product)]), "
                    + ".target(name: \"Unread\", dependencies: [\(product)])"
            )
            let index = Lint.Source.Index(imports: ["Sources/Kit/Kit.swift": [], "Tests/Kit Tests/Tests.swift": [.init(module: "Time", clauses: [], line: 1)]])
            let findings = Lint.Rule.`unimported product`.observe(Lint.Source.parsed(from: manifest, file: "Package.swift", index: index), .warning)
                .findings
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("`Kit`") == true)
        }

        @Test
        func `a symbol under an attribute is found only where the attribute is written`() throws {
            #expect(try `Lint.Rule Tests`.`unimported product Tests`.findings(source: "@_cdecl(\"now\") func now() {}") == 0)
            #expect(try `Lint.Rule Tests`.`unimported product Tests`.findings(source: "// @c is not written here\npublic func now() {}") == 1)
            #expect(try `Lint.Rule Tests`.`unimported product Tests`.findings(source: "", caller: "@c(now) func now() {}") == 1)
        }
    }

    extension `Lint.Rule Tests`.`unimported product Tests`.Integration {
        @Test(arguments: [Lint.Rule.`unimported product`, .`target import edge`])
        func `a manifest for one version of the tools is left to the one for all`(rule: Lint.Rule) {
            let source = "let package = Package(name: \"kit\", targets: [.target(name: \"Kit\", dependencies: [\"Time\"])])"
            let index = Lint.Source.Index(imports: ["Sources/Kit/Kit.swift": [.init(module: "Rogue", clauses: [], line: 1)]])
            let versioned = rule.observe(Lint.Source.parsed(from: source, file: "Package@swift-6.4.swift", index: index), .warning)
            #expect(versioned.findings.isEmpty)
            let plain = rule.observe(Lint.Source.parsed(from: source, file: "Package.swift", index: index), .warning)
            #expect(plain.findings.count == 1)
        }

        @Test
        func `a product is imported by the modules it holds, not by its own name`() throws {
            func count(_ module: Swift::String) throws -> Swift::Int {
                let fixture = try Lint.Source.Fixture(files: [
                    "Package.swift": "let package = Package(name: \"kit\", dependencies: [.package(path: \"time\")], targets: ["
                        + ".target(name: \"Kit\", dependencies: [.product(name: \"Time\", package: \"time\")])])",
                    "Sources/Kit/Kit.swift": "import \(module)",
                    "time/Package.swift": "let package = Package(name: \"time\", products: [.library(name: \"Time\", targets: [\"Clock Core\"])])",
                ])
                return Lint.Rule.`unimported product`.observe(fixture.parsed("Package.swift"), .warning).findings.count
            }
            #expect(try count("Clock_Core") == 0)
            #expect(try count("Time") == 1)
        }
    }
#endif
