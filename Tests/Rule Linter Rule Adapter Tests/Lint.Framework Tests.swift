#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Adapter

    @Suite struct `Lint.Framework Tests` {
        @Test(arguments: [
            ("Sources/PDFKit/A.swift", true), ("Sources/Lector PDFKit/A.swift", true), ("Sources/Lector Pay PDFKit Support/A.swift", true),
            ("Sources/Lector Core Data/A.swift", true), ("Sources/Lector Kit Store Kit/A.swift", true), ("Tests/Lector PDFKit Tests/A Tests.swift", true),
            ("Sources/PDFKit Lector/A.swift", false), ("Sources/Core Data/A.swift", false), ("Sources/Lector Core Some Data/A.swift", false),
            ("Sources/Lector/A.swift", false), ("A.swift", false),
        ])
        func `a target is glue when the words after its first name a framework, joined or apart`(path: Path::Path, holds: Swift::Bool) {
            #expect(Lint.Framework.isGlue(at: path) == holds)
        }

        @Test func `a test target is named for the target it tests`() {
            #expect(Lint.Framework.target(of: "Tests/Lector Tests/A.swift") == "Lector")
            #expect(Lint.Framework.target(of: "Sources/Lector Tests/A.swift") == "Lector Tests")
            #expect(Lint.Framework.target(of: "Tests/Support/A.swift") == "Support")
            #expect(Lint.Framework.target(of: "A.swift") == nil)
        }

        @Test(arguments: [
            ("SQLite", true), ("GRDB", true), ("StructuredQueries", true), ("Lector_SQLite", true), ("Lector_Schema", true), ("Lector_SQL", true), ("Lector_Store", true),
            ("Lector_PDFKit", true), ("Lector_SwiftUI", false), ("Store", false), ("PDFKit", false), ("Lector_Core", false), ("", false),
        ])
        func `a store and an adapter stand behind an interface, a view does not`(module: Swift::String, holds: Swift::Bool) {
            #expect(Lint.Framework.isBehindInterface(module) == holds)
        }

        static func layers(_ source: Swift::String, _ file: Swift::String) -> [Swift::String] {
            Lint.Framework.layers(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings.map(\.identifier)
        }

        @Test func `a feature and a view import no store and no adapter`() {
            let source = "import Lector\nimport Lector_Store\nimport Lector_PDFKit"
            #expect(Self.layers(source, "Sources/Lector Feature/A.swift") == ["layer import", "layer import"])
            #expect(Self.layers(source, "Sources/Lector SwiftUI/A.swift") == ["layer import", "layer import"])
        }

        @Test func `an adapter imports no store, and any other target is not judged`() {
            let source = "import Lector\nimport Lector_Store\nimport Lector_PDFKit"
            #expect(Self.layers(source, "Sources/Lector PDFKit/A.swift") == ["layer import"])
            #expect(Self.layers(source, "Sources/PDFKit/A.swift") == [])
            #expect(Self.layers(source, "Sources/Lector/A.swift") == [])
            #expect(Self.layers(source, "A.swift") == [])
        }

        @Test func `the finding names the module and the target that imports it`() {
            let file = Lint.Source.Name("Sources/Lector Feature/A.swift")
            let message = Lint.Framework.layers(Lint.Source.parsed(from: "import Lector_Store", file: file), .warning).findings.first?.message ?? ""
            #expect(message.contains("Lector_Store") && message.contains("Lector Feature"))
        }

        @Test func `a name with a suffix is owned by the targets that end in it, one without by none`() {
            #expect(Lint.Framework.API.owns("Lector PDFKit", "PDFPage"))
            #expect(!Lint.Framework.API.owns(" PDFKit", "PDFPage"))
            #expect(!Lint.Framework.API.owns("Lector", "PDFPage"))
            #expect(!Lint.Framework.API.owns(nil, "PDFPage"))
            #expect(!Lint.Framework.API.owns("Lector PDFKit", "Pipe"))
            #expect(!Lint.Framework.API.owns("Lector PDFKit", "unknown"))
        }
    }
#endif
