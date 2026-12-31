#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Scope
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `target import edge Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`target import edge Tests` {

        struct Fixture {
            let root: Swift::String

            init(manifest: Swift::String, files: [Swift::String: Swift::String]) throws(Failure) {
                do {
                    self.root = try Lint.Source.Fixture.temporary(prefix: "linter-rule-package-tests-")
                } catch {
                    throw Failure(reason: error.reason)
                }
                try Self.write(manifest, to: root + "/Package.swift")
                for (relative, content) in files {
                    try Self.write(content, to: root + "/" + relative)
                }
            }
        }
    }

    extension `Lint.Rule Tests`.`target import edge Tests`.Fixture {
        struct Failure: Swift::Error {
            let reason: Swift::String
        }
    }

    extension `Lint.Rule Tests`.`target import edge Tests`.Fixture {
        fileprivate static func write(
            _ content: Swift::String,
            to raw: Swift::String
        ) throws(Failure) {
            do {
                try Lint.Source.Fixture.write(content, to: raw)
            } catch {
                throw Failure(reason: error.reason)
            }
        }

        fileprivate func tearDown() {
            Lint.Source.Fixture.remove(root)
        }

        fileprivate func findings() throws(Failure) -> [Diagnostic.Record] {
            let manifestPath = root + "/Package.swift"
            guard let text = Lint.Rule.Scope.File.text(at: manifestPath) else {
                throw Failure(reason: "unreadable manifest: \(manifestPath)")
            }
            let parsed = Lint.Source.parsed(
                from: text,
                file: Lint.Source.Name(manifestPath),
                path: Path::Path(stringLiteral: "Package.swift")
            )
            return Lint.Rule.`target import edge`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`target import edge Tests` {
        static func manifest(
            targets: Swift::String,
            dependencies: Swift::String = ""
        ) -> Swift::String {
            """
            // swift-tools-version: 6.4
            import PackageDescription

            let package = Package(
                name: "fixture",
                dependencies: [\(dependencies)],
                targets: [\(targets)]
            )
            """
        }
    }

    extension `Lint.Rule Tests`.`target import edge Tests`.Unit {
        @Test
        func `undeclared import is flagged`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: """
                        .target(name: "A"),
                        .target(name: "B"),
                        """
                ),
                files: ["Sources/A/File.swift": "import B\n"]
            )
            defer { fixture.tearDown() }
            let findings = try fixture.findings()
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "target import edge")
                #expect(findings[0].message.contains("target 'A' imports 'B'"))
                #if os(Windows)
                    #expect(findings[0].message.contains("Sources\\A\\File.swift:1"))
                #else
                    #expect(findings[0].message.contains("Sources/A/File.swift:1"))
                #endif
            }
        }

        @Test
        func `declared same-package target dependency is accepted`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: """
                        .target(name: "A", dependencies: [.target(name: "B")]),
                        .target(name: "B"),
                        """
                ),
                files: ["Sources/A/File.swift": "import B\n"]
            )
            defer { fixture.tearDown() }
            #expect(try fixture.findings().isEmpty)
        }

        @Test
        func `target dependency is not materialized as a target declaration`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: """
                        .target(name: "A", dependencies: [.target(name: "B")]),
                        .target(name: "B"),
                        """
                ),
                files: [
                    "Sources/A/File.swift": "import B\n",
                    "Sources/B/File.swift": "import A\n",
                ]
            )
            defer { fixture.tearDown() }
            let findings = try fixture.findings()
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("target 'B' imports 'A'") == true)
        }

        @Test
        func `bare-string byName dependency resolves to a same-package target`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: """
                        .target(name: "A", dependencies: ["B"]),
                        .target(name: "B"),
                        """
                ),
                files: ["Sources/A/File.swift": "import B\n"]
            )
            defer { fixture.tearDown() }
            #expect(try fixture.findings().isEmpty)
        }

        @Test
        func `spaced target names normalize to underscored module names`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: """
                        .target(name: "Alpha Core", dependencies: [.target(name: "Beta Core")]),
                        .target(name: "Beta Core"),
                        """
                ),
                files: ["Sources/Alpha Core/File.swift": "import Beta_Core\n"]
            )
            defer { fixture.tearDown() }
            #expect(try fixture.findings().isEmpty)
        }

        @Test
        func `product dependency resolves member modules through a local path dep`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: """
                        .target(name: "A", dependencies: [.product(name: "Lib", package: "dep")]),
                        """,
                    dependencies: #".package(path: "dep")"#
                ),
                files: [
                    "Sources/A/File.swift": "import Member\n",
                    "dep/Package.swift": """
                    // swift-tools-version: 6.4
                    import PackageDescription
                    let package = Package(
                        name: "dep",
                        products: [.library(name: "Lib", targets: ["Member"])],
                        targets: [.target(name: "Member")]
                    )
                    """,
                ]
            )
            defer { fixture.tearDown() }
            #expect(try fixture.findings().isEmpty)
        }

        @Test
        func `import outside a resolved product dependency is flagged`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: """
                        .target(name: "A", dependencies: [.product(name: "Lib", package: "dep")]),
                        """,
                    dependencies: #".package(path: "dep")"#
                ),
                files: [
                    "Sources/A/File.swift": "import Rogue\n",
                    "dep/Package.swift": """
                    // swift-tools-version: 6.4
                    import PackageDescription
                    let package = Package(
                        name: "dep",
                        products: [.library(name: "Lib", targets: ["Member"])],
                        targets: [.target(name: "Member")]
                    )
                    """,
                ]
            )
            defer { fixture.tearDown() }
            let findings = try fixture.findings()
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].message.contains("imports 'Rogue'"))
            }
        }

        @Test
        func `test target sources under Tests are walked`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: """
                        .target(name: "A"),
                        .testTarget(name: "A Tests", dependencies: [.target(name: "A")]),
                        """
                ),
                files: ["Tests/A Tests/File.swift": "import A\nimport Undeclared\n"]
            )
            defer { fixture.tearDown() }
            let findings = try fixture.findings()
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].message.contains("target 'A Tests' imports 'Undeclared'"))
            }
        }

        @Test
        func `explicit target path is honored`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: """
                        .target(name: "A", path: "Custom/A"),
                        """
                ),
                files: ["Custom/A/File.swift": "import Undeclared\n"]
            )
            defer { fixture.tearDown() }
            #expect(try fixture.findings().count == 1)
        }
    }

    extension `Lint.Rule Tests`.`target import edge Tests`.Unit {
        @Test
        func `toolchain modules and underscored modules are exempt`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: """
                        .target(name: "A"),
                        """
                ),
                files: [
                    "Sources/A/File.swift": """
                    import Foundation
                    import Dispatch
                    public import Testing
                    internal import Synchronization
                    import _Concurrency
                    """
                ]
            )
            defer { fixture.tearDown() }
            #expect(try fixture.findings().isEmpty)
        }

        @Test
        func `each C library module is exempt`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: """
                        .target(name: "A"),
                        """
                ),
                files: [
                    "Sources/A/File.swift": """
                    #if canImport(Glibc)
                        internal import Glibc
                    #elseif canImport(Musl)
                        internal import Musl
                    #elseif canImport(Bionic)
                        internal import Bionic
                    #elseif canImport(WASILibc)
                        internal import WASILibc
                    #endif
                    """
                ]
            )
            defer { fixture.tearDown() }
            #expect(try fixture.findings().isEmpty)
        }

        @Test
        func `modules of Apple's C headers are exempt`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: """
                        .target(name: "A"),
                        """
                ),
                files: [
                    "Sources/A/File.swift": """
                    #if canImport(Darwin)
                        import MachO
                        import notify
                    #endif
                    """
                ]
            )
            defer { fixture.tearDown() }
            #expect(try fixture.findings().isEmpty)
        }

        @Test
        func `SDK frameworks and Foundation's Linux modules are exempt`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: """
                        .target(name: "A"),
                        """
                ),
                files: [
                    "Sources/A/File.swift": """
                    import FoundationNetworking
                    import FoundationXML
                    import SwiftUI
                    import AppKit
                    import Security
                    import CoreGraphics
                    import CoreImage
                    import ScreenCaptureKit
                    import CoreVideo
                    import CoreMedia
                    import Metal
                    import MetalKit
                    import AVFAudio
                    import Speech
                    import Vision
                    import CoreData
                    import AppIntents
                    import LocalAuthentication
                    """
                ]
            )
            defer { fixture.tearDown() }
            #expect(try fixture.findings().isEmpty)
        }

        @Test
        func `own module import is exempt`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: """
                        .target(name: "A"),
                        """
                ),
                files: ["Sources/A/File.swift": "import A\n"]
            )
            defer { fixture.tearDown() }
            #expect(try fixture.findings().isEmpty)
        }

        @Test
        func `unresolvable declared dependency degrades soft`() throws {

            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: """
                        .target(name: "A", dependencies: [.product(name: "Mystery", package: "nowhere")]),
                        """,
                    dependencies:
                        #".package(url: "https://github.com/no-such-org-f9/nowhere.git", branch: "main")"#
                ),
                files: ["Sources/A/File.swift": "import CouldBeAnything\n"]
            )
            defer { fixture.tearDown() }
            #expect(try fixture.findings().isEmpty)
        }

        @Test
        func `non-manifest files never fire`() {
            let parsed = Lint.Source.parsed(
                from: "import Anything\n",
                file: "Sources/A/File.swift",
                path: Path::Path(stringLiteral: "Sources/A/File.swift")
            )
            #expect(Lint.Rule.`target import edge`.observe(parsed, .warning).findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`target import edge Tests`.`Edge Case` {
        @Test
        func `imports inside comments never match`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: """
                        .target(name: "A"),
                        """
                ),
                files: [
                    "Sources/A/File.swift": """
                    // import Undeclared
                    /* import AlsoUndeclared */
                    let note = "see https://example.com//import Undeclared"
                    """
                ]
            )
            defer { fixture.tearDown() }
            #expect(try fixture.findings().isEmpty)
        }

        @Test
        func `scoped and attributed import forms are recognized`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: """
                        .target(name: "A"),
                        """
                ),
                files: [
                    "Sources/A/File.swift": """
                    @_spi(Internal) public import UndeclaredOne
                    internal import struct UndeclaredTwo.Inner
                    """
                ]
            )
            defer { fixture.tearDown() }
            let findings = try fixture.findings()
            #expect(findings.count == 2)
            let messages = findings.map(\.message).joined()
            #expect(messages.contains("UndeclaredOne"))
            #expect(messages.contains("UndeclaredTwo"))
        }

        @Test
        func `skip directories are pruned from the walk`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: """
                        .target(name: "A"),
                        """
                ),
                files: ["Sources/A/.build/Generated.swift": "import Undeclared\n"]
            )
            defer { fixture.tearDown() }
            #expect(try fixture.findings().isEmpty)
        }

        @Test
        func `excluded and copied files are not compiled and never flagged`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: """
                        .testTarget(
                            name: "A Tests",
                            exclude: ["Skipped.swift"],
                            resources: [.copy("Fixtures/"), .process("Processed")]
                        ),
                        """
                ),
                files: [
                    "Tests/A Tests/Skipped.swift": "import Excluded\n",
                    "Tests/A Tests/Fixtures/Consumer.swift": "import Copied\n",
                    "Tests/A Tests/FixturesBeside.swift": "import Beside\n",
                    "Tests/A Tests/Processed/File.swift": "import Compiled\n",
                ]
            )
            defer { fixture.tearDown() }
            let messages = try fixture.findings().map(\.message).joined()
            #expect(!messages.contains("Excluded"))
            #expect(!messages.contains("Copied"))
            #expect(messages.contains("imports 'Beside'"))
            #expect(messages.contains("imports 'Compiled'"))
        }

        @Test
        func `missing source directory contributes no findings`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: """
                        .target(name: "Ghost"),
                        """
                ),
                files: [:]
            )
            defer { fixture.tearDown() }
            #expect(try fixture.findings().isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`target import edge Tests`.Integration {
        static let single = `Lint.Rule Tests`.`target import edge Tests`.manifest(
            targets: """
                .target(name: "A", dependencies: [.product(name: "Lib", package: "dep")]),
                """,
            dependencies: #".package(url: "https://github.com/no-such-org-f9/dep.git", branch: "main")"#
        )

        @Test
        func `a single clone reads a dependency from build checkouts`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: Self.single,
                files: [
                    "Sources/A/File.swift": "import Member\nimport Rogue\n",
                    ".build/checkouts/dep/Package.swift": """
                    // swift-tools-version: 6.4
                    import PackageDescription
                    let package = Package(
                        name: "dep",
                        products: [.library(name: "Lib", targets: ["Member"])],
                        targets: [.target(name: "Member")]
                    )
                    """,
                ]
            )
            defer { fixture.tearDown() }
            let findings = try fixture.findings()
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("imports 'Rogue'") == true)
        }

        @Test
        func `a dependency with no checkout is named on its own line`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: Self.single,
                files: ["Sources/A/File.swift": "import Rogue\n"]
            )
            defer { fixture.tearDown() }
            let manifest = Package.Manifest.Declaration(tree: Parser.parse(source: Self.single))
            let reading = packageTargetImportEdgeDependencyManifests(root: fixture.root, manifest: manifest)
            #expect(reading.paths.isEmpty)
            #expect(reading.unread == ["dep"])
            let line = packageTargetImportEdgeUnreadLine(root: fixture.root, unread: reading.unread)
            #expect(line.contains("could not read the manifest of dep "))
            #expect(line.hasSuffix("\n"))
            #expect(line.dropLast().contains("\n") == false)
            #expect(try fixture.findings().isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`target import edge Tests`.`Edge Case` {
        static func messages(_ manifest: Swift::String, imports: [Path::Path: [Swift::String]]) -> [Swift::String] {
            var index = Lint.Source.Index()
            for (path, modules) in imports {
                index.merge(.collect(from: Parser.parse(source: modules.map { "import \($0)" }.joined(separator: "\n")), path: path))
            }
            return Lint.Rule.`target import edge`.observe(Lint.Source.parsed(from: manifest, file: "Package.swift", index: index), .warning)
                .findings.map(\.message)
        }

        @Test
        func `a manifest that is not on disk is judged by the imports the run read`() {
            let targets = """
                .target(name: "Kit", dependencies: ["Clock", .target(name: "Model"), .product(name: "Time Zone", package: "time")], exclude: ["Skipped", "Left.swift"]),
                .testTarget(name: "Kit Tests"),
                """
            let messages = Self.messages(
                `Lint.Rule Tests`.`target import edge Tests`.manifest(targets: targets),
                imports: [
                    "Sources/Kit/B.swift": ["Clock", "Model", "Time_Zone", "Kit", "Foundation", "_Hidden", "Rogue"],
                    "Sources/Kit/A.swift": ["Other"], "Sources/Kit/Skipped/C.swift": ["Skipped"], "Sources/Kit/Left.swift": ["Skipped"],
                    "Sources/Kitten/D.swift": ["Elsewhere"], "Tests/Kit Tests/E.swift": ["Kit"],
                ]
            )
            #expect(messages.count == 3)
            #expect(messages.first?.contains("Sources/Kit/A.swift:1: target 'Kit' imports 'Other'.") == true)
            #expect(messages.dropFirst().first?.contains("Sources/Kit/B.swift:7: target 'Kit' imports 'Rogue'.") == true)
            #expect(messages.last?.contains("Tests/Kit Tests/E.swift:1: target 'Kit Tests' imports 'Kit'.") == true)
        }

        @Test
        func `a manifest that is not on disk and has dependencies is not judged`() {
            for dependency in [".package(path: \"../time\")", ".package(url: \"https://github.com/rule-codes/time\", branch: \"main\")"] {
                let manifest = `Lint.Rule Tests`.`target import edge Tests`.manifest(targets: ".target(name: \"Kit\")", dependencies: dependency)
                #expect(Self.messages(manifest, imports: ["Sources/Kit/A.swift": ["Rogue"]]).isEmpty)
            }
        }

        @Test
        func `a dependency by name takes the modules of the product of that name`() throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(
                manifest: `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: ".target(name: \"Kit\", dependencies: [\"Lib\", \"Alone\"])",
                    dependencies: ".package(path: \"Vendor/dep\")"
                ),
                files: [
                    "Sources/Kit/A.swift": "import Member\nimport Alone\nimport Rogue\n",
                    "Vendor/dep/Package.swift": "let package = Package(name: \"dep\", products: [.library(name: \"Lib\", targets: [\"Member\", named])])",
                ]
            )
            defer { Lint.Source.Fixture.remove(fixture.root) }
            let findings = Lint.Rule.`target import edge`.observe(
                Lint.Source.parsed(
                    from: Lint.Rule.Scope.File.text(at: fixture.root + "/Package.swift") ?? "",
                    file: Lint.Source.Name(fixture.root + "/Package.swift"),
                    path: "Package.swift"
                ),
                .warning
            ).findings
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("Here: Sources/Kit/A.swift:3: target 'Kit' imports 'Rogue'.") == true)
        }

        @Test
        func `an address is read past its last slash, and one that names no repository is unread`() throws {
            let fixture = try Lint.Source.Fixture(files: [".build/checkouts/time/Package.swift": ""])
            let addresses = ["https://github.com/rule-codes/Time.git//", "time", "https://github.com/rule-codes/clock"].map { ".package(url: \"\($0)\", branch: \"main\")" }
            let source = "let package = Package(dependencies: [\(addresses.joined(separator: ", ")), .package(path: \"../none\")])"
            let manifest = Package.Manifest.Declaration(tree: Parser.parse(source: source))
            let reading = packageTargetImportEdgeDependencyManifests(root: fixture.root, manifest: manifest)
            #expect(reading.paths == [fixture.root + "/.build/checkouts/time/Package.swift"])
            #expect(reading.unread == ["../none", "time", "clock"])
        }

        @Test
        func `what could not be read is said once a package`() {
            #expect(packageTargetImportEdgeUnsaid("/a package of this test"))
            #expect(!packageTargetImportEdgeUnsaid("/a package of this test"))
        }
    }

    extension `Lint.Rule Tests`.`target import edge Tests`.Integration {
        @Test
        func `a run says once that a package's dependencies could not be read`() async throws {
            let fixture = try `Lint.Rule Tests`.`target import edge Tests`.Fixture(manifest: Self.single, files: ["Sources/A/File.swift": "import Rogue\n"])
            defer { Lint.Source.Fixture.remove(fixture.root) }
            let ended = await #expect(processExitsWith: .success, observing: [\.standardErrorContent]) {
                [root = fixture.root as Swift::String, source = Self.single as Swift::String] in
                for _ in 0..<3 {
                    let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(root + "/Package.swift"), path: "Package.swift")
                    #expect(Lint.Rule.`target import edge`.observe(parsed, .warning).findings.isEmpty)
                }
            }
            let line = packageTargetImportEdgeUnreadLine(root: fixture.root, unread: ["dep"])
            let said = Swift::String(decoding: ended?.standardErrorContent ?? [], as: Swift::UTF8.self)
            #expect(said.split(separator: line, omittingEmptySubsequences: false).count == 2)
        }

        @Test
        func `a target of the package goes before a product of its name, and a product that is not declared is its own module`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": `Lint.Rule Tests`.`target import edge Tests`.manifest(
                    targets: ".target(name: \"Model\"), .target(name: \"Kit\", dependencies: [\"Model\", .product(name: \"Unlisted\", package: \"dep\")])",
                    dependencies: ".package(path: \"dep\")"
                ),
                "Sources/Kit/A.swift": "import Model\nimport Unlisted\nimport Rogue\n",
                "dep/Package.swift": "let package = Package(name: \"dep\", products: [.library(name: \"Model\", targets: [\"Rogue\"])])",
            ])
            let messages = Lint.Rule.`target import edge`.observe(fixture.parsed("Package.swift"), .warning).findings.map(\.message)
            #expect(messages.count == 1)
            #expect(messages.first?.contains("imports 'Rogue'") == true)
        }

        @Test
        func `targets appended to the package are read as those in it`() {
            let manifest = Package.Manifest.Declaration(tree: Parser.parse(source: "package.targets.append(contentsOf: [.target(name: \"Kit\")])"))
            #expect(manifest.targets.map(\.name) == ["Kit"])
        }
    }
#endif
