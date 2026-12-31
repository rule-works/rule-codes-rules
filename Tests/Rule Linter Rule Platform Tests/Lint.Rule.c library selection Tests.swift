#if Command
    import Lint
    import Lint_Rule
    import Lint_Place
    import Lint_Rule_Test_Support
    import Fleet
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Manifest
    @testable import Rule_Linter_Rule_Platform

    extension `Lint.Rule Tests` {
        @Suite
        struct `c library selection Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`c library selection Tests` {
        static func observation(
            _ source: Swift::String,
            file: Swift::String = "Sources/Linux Kernel/Descriptor.swift",
            layer: Fleet.Repository.Layer? = .system
        ) -> Lint.Rule.Observation {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`c library selection`(in: Fleet.Repository.Standing(layer: layer)).observe(parsed, .warning)
        }

        static func repaired(_ source: Swift::String) -> Swift::String? {
            `Platform C Library Selection`.repaired(Parser.parse(source: source), library: "ISO_9945_C_Library")
        }
    }

    extension `Lint.Rule Tests`.`c library selection Tests`.Unit {
        @Test(arguments: [Fleet.Repository.Layer?.some(.standard), nil])
        func `each control yields its declared count`(layer: Fleet.Repository.Layer?) {
            for control in Lint.Rule.`c library selection`(in: Fleet.Repository.Standing(layer: layer)).controls {
                let observation = `Lint.Rule Tests`.`c library selection Tests`.observation(
                    control.source,
                    file: control.path.portable,
                    layer: layer
                )
                #expect(observation.findings.count == control.expectation.count, "\(control.id.underlying)")
                #expect(observation.applicability == control.applicability, "\(control.id.underlying)")
            }
        }

        @Test
        func `one library with a refusal of every other is no selection`() {
            let source = "#if canImport(Glibc)\nimport Glibc\n#else\n#error(\"no library\")\n#endif"
            #expect(`Lint.Rule Tests`.`c library selection Tests`.observation(source).findings.isEmpty)
            let two = source.replacing("#else", with: "#elseif canImport(Musl)\nimport Musl\n#else")
            #expect(`Lint.Rule Tests`.`c library selection Tests`.observation(two).findings.count == 1)
        }

        @Test
        func `an import and a qualified call become one import and one call`() {
            let source = """
                #if os(Linux)
                    #if canImport(Glibc)
                        internal import Glibc
                    #elseif canImport(Musl)
                        internal import Musl
                    #endif

                    func value(_ fd: Int32) -> Int {
                        #if canImport(Glibc)
                            let count = unsafe Glibc.read(fd)
                        #elseif canImport(Musl)
                            let count = unsafe Musl.read(fd)
                        #endif
                        return count
                    }
                #endif
                """
            #expect(
                `Lint.Rule Tests`.`c library selection Tests`.repaired(source) == """
                    #if os(Linux)
                        internal import ISO_9945_C_Library

                        func value(_ fd: Int32) -> Int {
                            let count = unsafe ISO_9945_C_Library.read(fd)
                            return count
                        }
                    #endif
                    """
            )
        }

        @Test
        func `the module comes from the target's own dependency`() {
            let graph = Package.Manifest.Declaration(
                tree: Parser.parse(
                    source: """
                        let package = Package(
                            name: "linux-kernel",
                            targets: [
                                .target(name: "Linux Kernel", dependencies: [.product(name: "ISO 9945 C Library", package: "iso-9945")]),
                                .target(name: "Linux Kernel Thread", dependencies: [.target(name: "Linux Kernel")]),
                            ]
                        )
                        """
                )
            )
            #expect(`Platform C Library Selection`.library(at: Path::Path(stringLiteral: "Sources/Linux Kernel/A.swift"), in: graph) == "ISO_9945_C_Library")
            #expect(`Platform C Library Selection`.library(at: Path::Path(stringLiteral: "Sources/Linux Kernel Thread/A.swift"), in: graph) == nil)
        }
    }

    extension `Lint.Rule Tests`.`c library selection Tests`.`Edge Case` {
        @Test
        func `a selection beside the import it repeats goes away`() {
            let source = """
                internal import ISO_9945_C_Library
                #if canImport(Glibc)
                    internal import Glibc
                #elseif canImport(Android)
                    internal import Android
                #endif
                """
            #expect(`Lint.Rule Tests`.`c library selection Tests`.repaired(source) == "internal import ISO_9945_C_Library\n")
        }

        @Test
        func `a call in a file without the import is not repaired`() {
            let source = """
                func close(_ fd: Int32) -> Int32 {
                    #if canImport(Darwin)
                        return Darwin.close(fd)
                    #elseif canImport(Glibc)
                        return Glibc.close(fd)
                    #elseif canImport(Musl)
                        return Musl.close(fd)
                    #endif
                }
                """
            #expect(`Lint.Rule Tests`.`c library selection Tests`.observation(source).findings.count == 1)
            #expect(`Lint.Rule Tests`.`c library selection Tests`.repaired(source) == nil)
        }

        @Test
        func `a call for Glibc and Musl outside a Linux branch is not found`() {
            let source = """
                func pause() {
                    #if canImport(Glibc)
                        Glibc.pause()
                    #elseif canImport(Musl)
                        Musl.pause()
                    #endif
                }
                """
            #expect(`Lint.Rule Tests`.`c library selection Tests`.observation(source).findings.isEmpty)
            #expect(`Lint.Rule Tests`.`c library selection Tests`.observation("#if os(Linux)\n\(source)\n#endif").findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`c library selection Tests` {
        static func proposal(_ source: Swift::String, layer: Fleet.Repository.Layer? = .system) -> Lint.Rule.Repair.Proposal {
            Lint.Rule.`c library selection`(in: Fleet.Repository.Standing(layer: layer))
                .repair(Lint.Source.parsed(from: source, file: "Sources/Linux Kernel/Descriptor.swift"))
        }

        static let selection = "#if canImport(Glibc)\nimport Glibc\n#elseif canImport(Musl)\nimport Musl\n#endif"

        @Test
        func `the repair is only for a platform package with a selection, and needs the library`() {
            guard case .unchanged = Self.proposal(Self.selection, layer: nil) else {
                Issue.record("another package is left")
                return
            }
            guard case .unchanged = Self.proposal("import Glibc") else {
                Issue.record("no selection is left")
                return
            }
            guard case .refused = Self.proposal(Self.selection) else {
                Issue.record("a target without the library is refused")
                return
            }
        }

        @Test
        func `a branch for another system, or one that does not refuse, is no selection`() {
            let branches = "#if canImport(Glibc)\nimport Glibc\n#elseif canImport(Musl)\nimport Musl\n"
            #expect(Self.observation(branches + "#else\n#error(\"none\")\n#endif").findings.count == 1)
            #expect(Self.observation(branches + "#else\n#warning(\"none\")\n#endif").findings.isEmpty)
            #expect(Self.observation(branches + "#else\nimport Kit\n#endif").findings.isEmpty)
            #expect(Self.observation(branches + "#else\n#error(\"none\")\nimport Kit\n#endif").findings.isEmpty)
            #expect(Self.observation(branches + "#elseif os(Linux)\nimport Kit\n#endif").findings.isEmpty)
            #expect(Self.observation("#if canImport(Glibc)\n@_exported import Glibc\n#elseif canImport(Musl)\n@_exported import Musl\n#endif").findings.isEmpty)
        }

        @Test
        func `a selection among members is found, and rewritten where the library is imported`() {
            let source = "import L\nstruct A {\n#if canImport(Darwin)\nvar a: Darwin.b\n#elseif canImport(Glibc)\nvar a: Glibc.b\n#elseif canImport(Musl)\nvar a: Musl.b\n#endif\n}\n"
            #expect(Self.observation(source).findings.count == 1)
            #expect(`Platform C Library Selection`.repaired(Parser.parse(source: source), library: "L") == "import L\nstruct A {\nvar a: L.b\n}\n")
        }

        @Test
        func `a selection inside another goes with it, and the text between two stays`() {
            let inner = "#if canImport(Darwin)\nimport Darwin\n#elseif canImport(Bionic)\nimport Bionic\n#endif"
            let source = "import L\n#if os(Linux)\n#if canImport(Glibc)\n\(inner)\n#elseif canImport(Musl)\n\(inner)\n#endif\n#endif\nlet é = 1\n\(Self.selection)\nlet b = 2\n"
            #expect(Self.observation(source).findings.count == 4)
            #expect(
                `Platform C Library Selection`.repaired(Parser.parse(source: source), library: "L")
                    == "import L\n#if os(Linux)\n\(inner)\n#endif\nlet é = 1\n\nlet b = 2\n"
            )
        }

        @Test
        func `a file outside every target has no library`() {
            let graph = Package.Manifest.Declaration(tree: Parser.parse(source: "let package = Package(name: \"a\", targets: [.target(name: \"A\")])"))
            #expect(`Platform C Library Selection`.library(at: Path::Path(stringLiteral: "Sources/B/B.swift"), in: graph) == nil)
        }

        @Test
        func `the repair takes the library of the target from its manifest, and is refused where the file does not import it`() throws {
            let manifest = "let package = Package(name: \"a\", targets: [.target(name: \"A\", dependencies: [.target(name: \"B C Library\")]), .target(name: \"B C Library\")])"
            let call = "func a() {\n#if canImport(Darwin)\nDarwin.b()\n#elseif canImport(Glibc)\nGlibc.b()\n#elseif canImport(Musl)\nMusl.b()\n#endif\n}\n"
            let fixture = try Lint.Source.Fixture(files: ["Package.swift": manifest])
            let rule = Lint.Rule.`c library selection`(in: Fleet.Repository.Standing(layer: .system))
            func repair(_ source: Swift::String) -> Lint.Rule.Repair.Proposal {
                rule.repair(
                    Lint.Source.parsed(
                        from: source,
                        file: Lint.Source.Name(fixture.root + "/Sources/A/A.swift"),
                        path: Path::Path(stringLiteral: "Sources/A/A.swift")
                    )
                )
            }
            guard case .edits(let edits) = repair(Self.selection), case .rewrite(_, let contents) = edits.first else {
                Issue.record("a target with the library is repaired")
                return
            }
            #expect(contents == "import B_C_Library")
            guard case .refused(.other(let code, _)) = repair(call) else {
                Issue.record("a file without the import is refused")
                return
            }
            #expect(code == "c-library-import")
        }
    }
#endif
