#if Command
    import Git
    import Lint
    import Lint_Place
    import Lint_Rule_Scope
    import Lint_Rule_Test_Support
    import Path
    import SwiftParser
    import Testing
    import Text

    @testable import Rule_Linter_Rule_Manifest

    @Suite
    struct `Manifest Tests` {
        @Test
        func `only the manifest at the repository's root is the root`() {
            #expect(Manifest.isRoot(path: "Package.swift"))
            #expect(Manifest.isRoot(path: "./Package.swift"))
            #expect(!Manifest.isRoot(path: "Benchmarks/Package.swift"))
            #expect(!Manifest.isRoot(path: "Package@swift-6.0.swift"))
            for (file, isRoot) in [("./Package.swift", true), ("Benchmarks/Package.swift", false)] {
                let read = Manifest.isRoot(Lint.Source.parsed(from: "", file: Lint.Source.Name(file)))
                #expect(read == isRoot, "\(file)")
            }
        }

        @Test
        func `a file belongs to the target of the last Sources folder above it, and a test to none`() {
            #expect(Manifest.target(ofPath: "Sources/Kit/Model/Value.swift") == "Kit")
            #expect(Manifest.target(ofPath: "census-app/Sources/App/App.swift") == "App")
            #expect(Manifest.target(ofPath: "Sources/Kit/Sources/Inner/Value.swift") == "Inner")
            #expect(Manifest.target(ofPath: "Sources/Value.swift") == nil)
            #expect(Manifest.target(ofPath: "Package.swift") == nil)
            #expect(Manifest.target(ofPath: "Tests/Fixtures/Sources/Kit/Value.swift") == nil)
        }

        @Test
        func `a licence is an upstream's when it names another holder and is not the AGPL, asked once or twice`() {
            let upstream = "MIT License\n\nCopyright (c) 2026 Upstream Holder"
            #expect(Manifest.isUpstream(.text(upstream)))
            #expect(Manifest.isUpstream(.text(upstream)))
            #expect(!Manifest.isUpstream(.text("MIT License\n\nCopyright (c) 2026 Coen ten Thije Boonkkamp")))
            #expect(!Manifest.isUpstream(.text("MIT License")))
            #expect(!Manifest.isUpstream(.absent))
            #expect(!Manifest.isUpstream(.unread))
        }

        @Test
        func `a finding on the whole file stands at its first line and column`() {
            let record = Manifest.record(
                Lint.Source.parsed(from: "\n\nlet x = 1", file: "Sources/Kit/Kit.swift"),
                severity: .error,
                identifier: "example",
                message: "text"
            )
            #expect(record.location.line == 1)
            #expect(record.location.column == 1)
            #expect(record.severity == .error)
            #expect(record.identifier == "example")
            #expect(record.message == "text")
        }

        @Test
        func `a publisher's own word is a namespace of its package, and no other word is`() {
            #expect(ManifestVendor.isNamespace("Stripe", of: "stripe-com-api"))
            #expect(ManifestVendor.isNamespace("Stripe", of: "swift-stripe-com"))
            #expect(!ManifestVendor.isNamespace("Api", of: "stripe-com-api"))
            #expect(!ManifestVendor.isNamespace("Stripe", of: "stripe-api"))
            #expect(!ManifestVendor.isNamespace("Stripe", of: "stripe"))
        }

        @Test
        func `a package of a publisher's domain has the words after it as its document`() {
            #expect(ManifestVendor("stripe-com-api")?.publisher == "stripe")
            #expect(ManifestVendor("stripe-com-api")?.document == ["api"])
            #expect(ManifestVendor("stripe-com") == nil)
        }

        @Test
        func `a package without a name has no concept, and so no primary target or product`() {
            let graph = Package.Manifest.Declaration(tree: Parser.parse(source: "let targets: [Target] = [.target(name: \"Kit\")]"))
            #expect(graph.targets.count == 1)
            #expect(graph.concept == nil)
            #expect(graph.primaryTarget == nil)
            #expect(graph.primaryProduct == nil)
        }

        @Test
        func `a file belongs to the innermost target of the kind asked`() {
            let graph = Package.Manifest.Declaration(
                tree: Parser.parse(
                    source: "let package = Package(name: \"kit\", targets: [.target(name: \"Inner\", path: \"Kit/Inner\"), "
                        + ".target(name: \"Outer\", path: \"Kit\"), .testTarget(name: \"Checks\", path: \"Kit/Inner/Checks\")])"
                )
            )
            #expect(graph.target(at: "Kit/Inner/A.swift")?.name == "Inner")
            #expect(graph.target(at: "Kit/A.swift")?.name == "Outer")
            #expect(graph.target(at: "Kit/Inner/Checks/A.swift")?.name == "Checks")
            #expect(graph.target(at: "Kit/Inner/Checks/A.swift", of: .regular)?.name == "Inner")
            #expect(graph.target(at: "Other/A.swift") == nil)
        }

        @Test
        func `a dependency's owner is read from its address`() {
            let graph = Package.Manifest.Declaration(
                tree: Parser.parse(
                    source: "let package = Package(name: \"kit\", dependencies: ["
                        + ".package(url: \"https://github.com/rule-codes/clock\", branch: \"main\"), .package(path: \"../time\")])"
                )
            )
            #expect(graph.dependencies.map(\.owner) == ["rule-codes", nil])
        }

        @Test
        func `an address on GitHub without a repository has its owner as coordinate`() {
            #expect(Manifest.Foreign.coordinate("https://github.com/Rule-Codes") == "rule-codes")
            #expect(Manifest.Foreign.coordinate("https://github.com/Rule-Codes/JSON.git") == "rule-codes/json")
        }
    }
#endif
