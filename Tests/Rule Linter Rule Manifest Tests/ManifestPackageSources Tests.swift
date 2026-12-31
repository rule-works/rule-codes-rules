#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Scope
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    @Suite
    struct `ManifestPackageSources Tests` {
        static func fixture() throws -> Lint.Source.Fixture {
            try Lint.Source.Fixture(files: [
                "Package.swift": """
                let package = Package(name: "owner", targets: [
                    .target(name: "Outer", path: "Kit"), .target(name: "Inner", path: "Kit/Inner"), .target(name: "Gone"),
                    .target(name: "Bad\u{0}Name"), .testTarget(name: "Outer Tests"),
                ])
                """,
                "Kit/Outer.swift": "public enum Outer {}",
                "Kit/Inner/Inner.swift": "public enum Inner {}",
                "Tests/Outer Tests/Tests.swift": "",
            ])
        }

        @Test
        func `a file belongs to the innermost target above it`() throws {
            let fixture = try Self.fixture()
            let sources = ManifestPackageSources.of(root: fixture.root)
            #expect(sources?.files == ["Outer": ["Kit/Outer.swift"], "Inner": ["Kit/Inner/Inner.swift"]])
            #expect(sources?.paths == ["Kit/Inner/Inner.swift", "Kit/Outer.swift"])
            #expect(sources?.facts["Kit/Inner/Inner.swift"]?.declarations.map(\.path) == [["Inner"]])
            #expect(sources?.target(containing: "Kit/Inner/Inner.swift")?.name == "Inner")
            #expect(sources?.target(containing: "Kit/Outer.swift")?.name == "Outer")
            #expect(sources?.target(containing: "Tests/Outer Tests/Tests.swift") == nil)
            #expect(sources?.target(containing: nil) == nil)
        }

        @Test
        func `a package is read once, and its graph is then the one that was read`() throws {
            let fixture = try Self.fixture()
            #expect(ManifestPackageSources.graph(root: fixture.root)?.name == "owner")
            #expect(ManifestPackageSources.of(root: fixture.root) != nil)
            try Lint.Source.Fixture.write("let package = Package(name: \"changed\")", to: fixture.root + "/Package.swift")
            #expect(ManifestPackageSources.of(root: fixture.root)?.graph.name == "owner")
            #expect(ManifestPackageSources.graph(root: fixture.root)?.name == "owner")
        }

        @Test
        func `a package is found from a file named from the folder the run began in`() throws {
            let fixture = try Self.fixture()
            let up = Swift::String(repeating: "../", count: 32) + fixture.root.dropFirst() + "/Package.swift"
            for (file, name) in [("./" + up, "owner"), (up, nil)] {
                let sources = ManifestPackageSources.of(Lint.Source.parsed(from: "", file: Lint.Source.Name(file), path: "Package.swift"))
                #expect(sources?.graph.name == name, "\(file)")
            }
        }

        @Test
        func `a folder without a manifest has no sources`() {
            #expect(ManifestPackageSources.of(root: "/no such folder") == nil)
            #expect(ManifestPackageSources.graph(root: "/no such folder") == nil)
            for file: Lint.Source.Name in ["./no such folder/Package.swift", "./Other.swift", "Package.swift"] {
                let sources = ManifestPackageSources.of(Lint.Source.parsed(from: "", file: file, path: "Package.swift"))
                #expect(sources == nil)
            }
        }

        @Test
        func `a path is written with slashes, and the Swift files of a folder come with their text`() throws {
            #expect(manifestPortable("a\\b/c") == "a/b/c")
            let fixture = try Self.fixture()
            let files = manifestSwiftFiles(under: fixture.root + "/Kit")
            #expect(files.map(\.path) == [fixture.root + "/Kit/Inner/Inner.swift", fixture.root + "/Kit/Outer.swift"])
            #expect(files.map(\.text) == ["public enum Inner {}", "public enum Outer {}"])
            #expect(manifestSwiftFiles(under: "a\u{0}b").isEmpty)
            #expect(manifestEntries(of: fixture.root + "/Kit") == ["Inner", "Outer.swift"])
            #expect(manifestEntries(of: "a\u{0}b").isEmpty)
        }
    }
#endif
