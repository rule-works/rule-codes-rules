#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule_Linter_Rule_Product
    import Testing

    @Suite
    struct `ProductPlace Tests` {
        @Test
        func `the first target of a package below the root is read from the manifest of that package`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": #"let package = Package(name: "census", products: [.library(name: "Census", targets: ["Census"])], targets: [.target(name: "Census")])"#,
                "kit/Package.swift": #"let package = Package(name: "kit", products: [.library(name: "Kit", targets: ["Kit"])], targets: [.target(name: "Kit")])"#,
            ])
            func place(_ path: Swift::String) -> ProductPlace? {
                ProductPlace(Lint.Source.parsed(from: "", file: Lint.Source.Name(fixture.root + "/" + path), path: Path::Path(stringLiteral: path)))
            }
            #expect(place("kit/Sources/Kit/A.swift")?.primary == true)
            #expect(place("kit/Sources/Census/A.swift")?.primary == false)
            #expect(place("Sources/Census/A.swift")?.primary == true)
            #expect(place("Sources/Kit/A.swift")?.primary == false)
        }
    }
#endif
