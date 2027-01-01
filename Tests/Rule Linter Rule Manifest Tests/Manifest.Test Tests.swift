#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Scope
    import Lint_Rule_Test_Support
    import SwiftParser
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    @Suite
    struct `Manifest.Test Tests` {
        static let sources: [Path::Path] = [
            "Sources/Owner/Model/`Value`.swift", "Sources/Owner/Owner.swift", "Kit/Kit.swift", "Sources/Owner Tool/Tool.swift", "Sources/Owner/notes.txt",
        ]

        static func source(
            _ path: Path::Path,
            in root: Swift::String? = nil,
            sources: [Path::Path] = [],
            license: Lint.Source.Index.License = .unread
        ) -> Lint.Source.Parsed {
            let imports = Swift::Dictionary(uniqueKeysWithValues: sources.map { ($0, [Lint.Source.Index.Import]()) })
            return Lint.Source.parsed(
                from: "",
                file: Lint.Source.Name((root.map { $0 + "/" } ?? "") + path.portable),
                path: path,
                index: .init(license: license, imports: imports)
            )
        }

        static func fixture() throws -> Lint.Source.Fixture {
            try Lint.Source.Fixture(files: [
                "Package.swift": """
                let package = Package(name: "owner", dependencies: [.package(url: "https://github.com/rule-codes/clock", branch: "main")], targets: [
                    .target(name: "Owner"),
                    .target(name: "Owner Kit", path: "Kit"),
                    .executableTarget(name: "Owner Tool"),
                    .testTarget(name: "Owner Tests", dependencies: ["Owner", .product(name: "Clock", package: "clock")]),
                    .testTarget(name: "Mixed Tests", dependencies: ["Owner Kit", "Owner Tool"], path: "Checks/Mixed"),
                    .testTarget(name: "Owner Journeys", dependencies: ["Owner"]),
                ])
                """
            ])
        }

        @Test
        func `a test file is read into its target, its folders and the subject it names`() {
            let test = Manifest.Test(Self.source("Tests/Owner Tests/Model/`Value` Tests.swift"))
            #expect(test?.target == "Owner Tests")
            #expect(test?.base == "Tests/Owner Tests")
            #expect(test?.folders == ["Model"])
            #expect(test?.stem == "Value Tests")
            #expect(test?.subject == "Value")
            #expect(test?.live == false)
            #expect(test?.front == false)
            #expect(test?.sources == nil)
            let support = Manifest.Test(Self.source("Tests/Owner Tests/Fixture.swift"))
            #expect(support?.stem == "Fixture")
            #expect(support?.subject == nil)
        }

        @Test
        func `live tests and journeys go in by the front`() {
            let live = Manifest.Test(Self.source("Tests/Owner Live Tests/Owner Tests.swift"))
            #expect(live?.live == true)
            #expect(live?.front == true)
            let journeys = Manifest.Test(Self.source("Tests/Owner Journeys/Buying Tests.swift"))
            #expect(journeys?.live == false)
            #expect(journeys?.front == true)
        }

        @Test
        func `the tests of a target whose own name ends in Live are not live`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": """
                let package = Package(name: "time-to-live", targets: [
                    .target(name: "Time To Live"),
                    .target(name: "Owner"),
                    .testTarget(name: "Time To Live Tests", dependencies: ["Time To Live"]),
                    .testTarget(name: "Owner Live Tests", dependencies: ["Owner"]),
                ])
                """
            ])
            let root = fixture.root
            let own = Manifest.Test(Self.source("Tests/Time To Live Tests/Value Tests.swift", in: root))
            #expect(own?.live == false)
            #expect(own?.front == false)
            let live = Manifest.Test(Self.source("Tests/Owner Live Tests/Owner Tests.swift", in: root))
            #expect(live?.live == true)
            #expect(live?.front == true)
        }

        @Test(
            arguments: [
                "Sources/Owner/Owner Tests.swift", "Tests/Owner Tests.swift", "Tests/Support/Fixture.swift", "Tests/Owner Tests/notes.txt",
                "Tests/Owner Tests/Package.swift", "Tests/Owner Tests/Fixtures/Case Tests.swift", "Tests/Owner Tests/.hidden/Case Tests.swift",
            ] as [Path::Path]
        )
        func `any other file is no test`(path: Path::Path) {
            let test = Manifest.Test(Self.source(path))
            #expect(test == nil, "\(path.portable)")
        }

        @Test
        func `a test under an upstream's licence is not read`() {
            let source = Self.source("Tests/Owner Tests/Owner Tests.swift", license: .text("Copyright (c) 2026 Upstream Holder"))
            let test = Manifest.Test(source)
            #expect(test == nil)
        }

        @Test
        func `without a manifest the sources are those of the folder the target is named for`() {
            func sources(_ path: Path::Path) -> [Manifest.Test.Source]? { Manifest.Test(Self.source(path, sources: Self.sources))?.sources }
            #expect(
                sources("Tests/Owner Tests/Owner Tests.swift") == [
                    .init(folders: ["Model"], stem: "Value"), .init(folders: [], stem: "Owner"),
                ]
            )
            #expect(sources("Tests/Owner Journeys/Owner Tests.swift")?.map(\.stem) == ["Tool", "Value", "Owner"])
            #expect(sources("Tests/Other Tests/Owner Tests.swift") == nil)
        }

        @Test
        func `with a manifest the sources are those of the tested target, or of the targets the test depends on`() throws {
            let fixture = try Self.fixture()
            let root = fixture.root
            func test(_ path: Path::Path) -> Manifest.Test? { Manifest.Test(Self.source(path, in: root, sources: Self.sources)) }
            #expect(test("Tests/Owner Tests/Owner Tests.swift")?.sources?.map(\.stem) == ["Value", "Owner"])
            let mixed = test("Checks/Mixed/Deep/Kit Tests.swift")
            #expect(mixed?.target == "Mixed Tests")
            #expect(mixed?.base == "Checks/Mixed")
            #expect(mixed?.folders == ["Deep"])
            #expect(mixed?.sources?.map(\.stem) == ["Kit", "Tool"])
            #expect(test("Tests/Owner Journeys/Buying Tests.swift")?.sources?.map(\.stem) == ["Value", "Owner", "Kit", "Tool"])
            #expect(test("Tests/Undeclared Tests/Owner Tests.swift")?.sources == nil)
        }

        @Test
        func `a test takes a product when its own target names it`() throws {
            let fixture = try Self.fixture()
            let root = fixture.root
            let owner: Path::Path = "Tests/Owner Tests/Owner Tests.swift"
            let mixed: Path::Path = "Checks/Mixed/Kit Tests.swift"
            let clock = Manifest.Test(Self.source(owner, in: root))?.takes(product: "Clock", in: Self.source(owner, in: root))
            #expect(clock == true)
            let target = Manifest.Test(Self.source(owner, in: root))?.takes(product: "Owner", in: Self.source(owner, in: root))
            #expect(target == false)
            let other = Manifest.Test(Self.source(mixed, in: root))?.takes(product: "Clock", in: Self.source(mixed, in: root))
            #expect(other == false)
            let alone = Manifest.Test(Self.source(owner))?.takes(product: "Clock", in: Self.source(owner))
            #expect(alone == false)
        }
    }
#endif
