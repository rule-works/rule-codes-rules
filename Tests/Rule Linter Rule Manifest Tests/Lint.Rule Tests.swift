#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Scope
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `manifest rule Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`manifest rule Tests` {
        static let rules: [Lint.Rule] = [
            .`bare string dependency`, .`canonical settings tail`, .`declarative manifest`, .`default isolation`, .`default trait`,
            .`foreign package`, .`foundation integration leaf target`, .`no primary target`, .`package cycle`, .`package name affix`,
            .`package policy revision 1`, .`path dependency`, .`platform floor`, .`product name`, .`repository name`,
            .`repository name of a product`, .`repository name of a standards package`, .`standard name`, .`stratum target`,
            .`target kind`, .`test support dependency`, .`test target naming`, .`trait conditional product dependency`,
            .`trait consistency`, .`ui test target`, .`unnamed product trait`, .`unused package dependency`,
        ]

        static let folders: [Lint.Rule] = [
            .`file kind`, .`markdown file`, .`nested library package`, .`package readme`, .`package readme beside the sweep`,
        ]

        static func messages(_ rule: Lint.Rule, _ source: Swift::String, index: Lint.Source.Index = .init()) -> [Swift::String] {
            rule.observe(Lint.Source.parsed(from: source, file: "Package.swift", index: index), .warning).findings.map(\.message)
        }
    }

    extension `Lint.Rule Tests`.`manifest rule Tests`.Unit {
        @Test(arguments: `Lint.Rule Tests`.`manifest rule Tests`.rules + `Lint.Rule Tests`.`manifest rule Tests`.folders)
        func `each control yields its finding count`(rule: Lint.Rule) {
            #expect(!rule.outcomes().isEmpty)
            for outcome in rule.outcomes() { #expect(outcome.holds, "\(outcome)") }
        }

        @Test
        func `a prefix or a suffix that says nothing of the concept is named with the package`() {
            let messages = `Lint.Rule Tests`.`manifest rule Tests`.messages(
                .`package name affix`,
                "let package = Package(name: \"swift-census\")"
            )
            #expect(messages.count == 1)
            #expect(messages.first?.contains("Rename `swift-census` to its concept.") == true)
        }

        @Test
        func `a package without a readme is named by its folder, and the root by its own words`() {
            let messages = `Lint.Rule Tests`.`manifest rule Tests`.messages(
                .`package readme`,
                "let package = Package(name: \"census\")",
                index: .init(documents: ["census-app/README.md"], packages: ["census-server", "census-app", "Tests/Fixtures/Valid"])
            )
            #expect(messages.count == 2)
            #expect(messages.first?.contains("The repository's root has none; add one.") == true)
            #expect(messages.last?.contains("The leaf `census-server` has none; add one.") == true)
        }

        @Test
        func `where the sweep writes the readme only a leaf needs one`() {
            let messages = `Lint.Rule Tests`.`manifest rule Tests`.messages(
                .`package readme beside the sweep`,
                "let package = Package(name: \"census\")",
                index: .init(documents: [], packages: ["census-server"])
            )
            #expect(messages.count == 1)
            #expect(messages.first?.contains("The leaf `census-server` has none; add one.") == true)
        }

        @Test
        func `a nested package is named by its manifest`() {
            let messages = `Lint.Rule Tests`.`manifest rule Tests`.messages(
                .`nested library package`,
                "let package = Package(name: \"buffer\")",
                index: .init(packages: ["Examples", "Benchmarks", "Tests/Fixtures/Valid"])
            )
            #expect(messages.count == 2)
            #expect(messages.first?.contains("`Benchmarks/Package.swift` is a second package") == true)
            #expect(messages.last?.contains("`Examples/Package.swift` is a second package") == true)
        }

        @Test
        func `a target of tests on the screen is named, and one that only ends alike is not`() {
            let messages = `Lint.Rule Tests`.`manifest rule Tests`.messages(
                .`ui test target`,
                "let package = Package(name: \"census\", targets: [.testTarget(name: \"UI Tests\"), .testTarget(name: \"Census UI Tests\"), "
                    + ".testTarget(name: \"GUI Tests\"), .target(name: \"Kit UI Tests\")])"
            )
            #expect(messages.count == 2)
            #expect(messages.first?.contains("Fold `UI Tests` into the feature's tests.") == true)
            #expect(messages.last?.contains("Fold `Census UI Tests` into the feature's tests.") == true)
        }

        @Test
        func `a nested package's name is no name of a repository`() {
            let source = "let package = Package(name: \"swift-sockets\")"
            for rule: Lint.Rule in [.`repository name`, .`standard name`, .`package cycle`] {
                let nested = rule.observe(Lint.Source.parsed(from: source, file: "Benchmarks/Package.swift"), .warning)
                #expect(nested.findings.isEmpty)
                #expect(nested.applicability == .inapplicable)
            }
        }

        @Test
        func `a server's release script is admitted, and an app's is named`() {
            let messages = `Lint.Rule Tests`.`manifest rule Tests`.messages(
                .`file kind`,
                "let package = Package(name: \"delivery\")",
                index: .init(documents: ["delivery-server/release.sh", "delivery-app/release.sh", "/"], packages: ["delivery-server", "delivery-app"])
            )
            #expect(messages.count == 1)
            #expect(messages.first?.contains("`delivery-app/release.sh` is a script") == true)
        }

        @Test
        func `a name with a dot is not read as words`() {
            let observation = Lint.Rule.`repository name`.observe(
                Lint.Source.parsed(from: "let package = Package(name: \"rule.sockets\")", file: "Package.swift"),
                .warning
            )
            #expect(observation.applicability == .inapplicable)
        }
    }

    extension `Lint.Rule Tests`.`manifest rule Tests`.`Edge Case` {
        @Test(arguments: `Lint.Rule Tests`.`manifest rule Tests`.rules)
        func `a nested Package.swift that declares no package is passed over`(rule: Lint.Rule) {
            let observation = rule.observe(
                Lint.Source.parsed(from: "public enum Package {}", file: "Kit/Package.swift"),
                .warning
            )
            #expect(observation.findings.isEmpty)
            #expect(observation.applicability == .inapplicable)
        }

        @Test(arguments: [
            Lint.Rule.`canonical settings tail`, .`platform floor`, .`test target naming`, .`trait conditional product dependency`,
        ])
        func `a nested Package.swift that declares no package is not repaired`(rule: Lint.Rule) {
            guard case .unchanged = rule.repair(Lint.Source.parsed(from: "public enum Package {}", file: "Kit/Package.swift"))
            else {
                Issue.record("\(rule.id.underlying) proposes a repair")
                return
            }
        }

        @Test(arguments: [
            Lint.Rule.`no primary target`, .`product name`, .`stratum target`, .`trait conditional product dependency`, .`target kind`,
        ])
        func `a manifest whose targets are computed is unmeasured`(rule: Lint.Rule) {
            let source = """
                let package = Package(
                    name: "owner",
                    products: [.library(name: "Owner", targets: ["Owner"])],
                    targets: [.target(name: "Owner", dependencies: shared)]
                )
                """
            let observation = rule.observe(Lint.Source.parsed(from: source, file: "Package.swift"), .warning)
            #expect(observation.coverage == .unmeasured(.unsupportedSourceShape("computed target dependencies 'shared'")))
        }
    }

    extension `Lint.Rule Tests`.`manifest rule Tests`.Integration {
        static func messages(of rule: Lint.Rule, _ files: [Swift::String: Swift::String]) throws -> [Swift::String] {
            let fixture = try Lint.Source.Fixture(files: files)
            return rule.observe(fixture.parsed("Package.swift"), .warning).findings.map(\.message)
        }

        @Test
        func `a dependency that depends on the package is found by its folder's name or its own`() throws {
            let own = "let package = Package(name: \"Owner\", dependencies: [.package(url: \"https://github.com/rule-codes/clock\", branch: \"main\")])"
            func messages(_ dependency: Swift::String) throws -> [Swift::String] {
                try Self.messages(
                    of: .`package cycle`,
                    ["Package.swift": own, ".build/checkouts/clock/Package.swift": "let package = Package(name: \"clock\", dependencies: [\(dependency)])"]
                )
            }
            let address = try messages(".package(url: \"https://github.com/rule-codes/owner\", branch: \"main\")")
            #expect(address.count == 1)
            #expect(address.first?.contains("`owner` depends on `clock`, which depends on `owner`") == true)
            #expect(try messages(".package(name: \"Owner\", path: \"../elsewhere\")").count == 1)
            #expect(try messages(".package(url: \"https://github.com/rule-codes/time\", branch: \"main\")").isEmpty)
            #expect(try Self.messages(of: .`package cycle`, ["Package.swift": own]).isEmpty)
        }

        @Test
        func `the files of a repository on disk are read, but for hidden and built ones`() throws {
            let messages = try Self.messages(
                of: .`file kind`,
                [
                    "Package.swift": "let package = Package(name: \"buffer\")",
                    "Makefile": "all:", "GNUmakefile": "all:", ".hidden.sh": "", ".github/run.sh": "", ".build/run.sh": "",
                    "node_modules/run.js": "", "Scripts/Run.PY": "", "Sources/Buffer/buffer.c": "", "Sources/Buffer Shims/shim.c": "",
                    "Tests/Buffer Tests/probe.c": "", "Sources/Buffer/Buffer.swift": "", "LICENSE": "",
                ]
            )
            #expect(messages.count == 4)
            #expect(messages.contains { $0.contains("`Makefile` is a Makefile") })
            #expect(messages.contains { $0.contains("`GNUmakefile` is a Makefile") })
            #expect(messages.contains { $0.contains("`Scripts/Run.PY` is a script") })
            #expect(messages.contains { $0.contains("`Sources/Buffer/buffer.c` is C outside a `… Shims` target") })
        }
    }
#endif
