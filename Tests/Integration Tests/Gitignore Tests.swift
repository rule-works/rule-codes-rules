#if Command
    import Fleet
    import Fleet_Command
    import Fleet_Policy
    import Foundation
    import Standard_Library_Extensions_Test_Support
    import Testing

    @Suite
    struct `Gitignore Tests` {
        @Test(arguments: ["package", "generator"])
        func `the generated gitignore of a library admits NOTICE.md and no DocC catalog`(_ kind: String) throws {
            let lines = try Gitignore.text(kind).split(separator: "\n").map(String.init)
            #expect(!lines.contains("!**/*.docc/**/*.md"))
            #expect(lines.contains("!/NOTICE.md") && !lines.contains("!NOTICE.md"))
        }

        @Test
        func `every canon text of the folder has a kind`() throws {
            let folder = URL(fileURLWithPath: Gitignore.file("package")).deletingLastPathComponent().path
            let files = try FileManager.default.contentsOfDirectory(atPath: folder).sorted()
            #expect(files == Gitignore.kinds.map { "gitignore-\($0).txt" })
        }

        #if !os(Windows)
            @Test(.hang, arguments: Gitignore.kinds)
            func `the command renders each canon text whole`(_ kind: String) async throws {
                let ended = await #expect(processExitsWith: .success, observing: [\.standardOutputContent]) { [file = Gitignore.file(kind) as String] in
                    await Fleet.Application.run(under: .empty, arguments: ["rule", "codes", "ci", "--", "render-gitignore", "--canon", file])
                }
                let out = String(decoding: try #require(ended).standardOutputContent, as: UTF8.self)
                #expect(out == (try Gitignore.text(kind)))
            }
        #endif
    }
#endif
