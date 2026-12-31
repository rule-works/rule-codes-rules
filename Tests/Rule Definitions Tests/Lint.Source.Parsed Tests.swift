#if Command
    import Byte
    import Lint
    import Lint_Place
    import Path
    import Rule_Definitions
    import SwiftParser
    import SwiftSyntax
    import Testing

    @Suite struct `Lint.Source.Parsed Tests` {
        @Test(arguments: [("/work/Kit/A.swift", "/work/Kit/A.swift"), ("", "Sources/Kit/A.swift")])
        func `the address of a file is the name it was read under, and its place where that names no file`(name: Swift::String, address: Swift::String) {
            let path: Path::Path = "Sources/Kit/A.swift"
            var manager = Source.Manager()
            let file = manager.register(fileID: name, filePath: path, content: [Byte](utf8: "let a = 1"))
            let tree = Parser.parse(source: "let a = 1")
            let parsed = Lint.Source.Parsed(file: file, path: path, tree: tree, converter: SourceLocationConverter(fileName: "A.swift", tree: tree))
            #expect(parsed.address.portable == address)
        }
    }
#endif
