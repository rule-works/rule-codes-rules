#if Command
    import Lint_Place
    import Path
    import Rule_Definitions
    import Testing

    @Suite struct `Guidance.Condition Tests` {
        typealias Condition = Guidance.Condition<Lint.Place>

        static func holds(_ condition: Condition, _ paths: [Swift::String], in repository: Lint.Place.Repository? = nil) -> [Swift::String] {
            paths.filter { condition(Lint.Place(Path::Path(stringLiteral: $0), in: repository)) }
        }

        @Test func `a target is under Sources or Tests, and a file beside them is in none`() {
            let paths = ["Sources/Kit/Kit.swift", "Sources/Kit.swift", "Tests/Kit Tests/Kit Tests.swift", "Package.swift", "Kit/Kit.swift"]
            #expect(Self.holds(.inTarget, paths) == ["Sources/Kit/Kit.swift", "Tests/Kit Tests/Kit Tests.swift"])
        }

        @Test func `a shipped target is under the first Sources, not under Tests, and a host target may stand under Hosts`() {
            let paths = [
                "Sources/Kit/Kit.swift", "./Sources/Kit/Deep/Kit.swift", "app/Sources/Kit/Kit.swift", "Sources/Kit.swift", "Tests/Sources/Kit/Kit.swift",
                "Tests/Kit Tests/Kit Tests.swift", "Hosts/App/App.swift", "app/Hosts/App.swift", "Hosts", "Kit.swift", "Sources",
            ]
            #expect(Self.holds(.shippedTarget, paths) == ["Sources/Kit/Kit.swift", "./Sources/Kit/Deep/Kit.swift", "app/Sources/Kit/Kit.swift"])
            #expect(
                Self.holds(.hostOrSourceTarget, paths) == [
                    "Sources/Kit/Kit.swift", "./Sources/Kit/Deep/Kit.swift", "app/Sources/Kit/Kit.swift", "Tests/Sources/Kit/Kit.swift", "Hosts/App/App.swift",
                    "app/Hosts/App.swift",
                ]
            )
        }

        @Test func `a host target ends in the word Host and is not a test`() {
            let paths = ["Sources/Kit Host/Kit.swift", "Sources/Host/Host.swift", "Sources/Kit Hosts/Kit.swift", "Tests/Kit Host/Kit Tests.swift", "Kit Host.swift"]
            #expect(Self.holds(.`host target`, paths) == ["Sources/Kit Host/Kit.swift", "Sources/Host/Host.swift"])
        }

        @Test func `the tests of a feature stand in a Feature Tests target`() {
            let paths = ["Tests/Kit Feature Tests/A.swift", "./Tests/Kit Feature Tests/Deep/A.swift", "Tests/Kit Tests/A.swift", "Tests/Kit Feature Tests", "Sources/Kit Feature Tests/A.swift"]
            #expect(Self.holds(.`feature tests`, paths) == ["Tests/Kit Feature Tests/A.swift", "./Tests/Kit Feature Tests/Deep/A.swift"])
        }

        @Test func `a manifest is told by its name, its place or both`() {
            let paths = [
                "Package.swift", "./Package.swift", "Package@swift-6.2.swift", "app/Package.swift", "Sources/Kit/Package.swift", "Plugins/Kit/Package.swift", "Package@swift-6.2.txt",
                "MyPackage.swift", "App.xcodeproj/project.pbxproj", "Kit.swift",
            ]
            #expect(Self.holds(.manifest, paths) == ["Package.swift", "./Package.swift", "Package@swift-6.2.swift", "app/Package.swift"])
            #expect(
                Self.holds(.manifestFile, paths) == [
                    "Package.swift", "./Package.swift", "Package@swift-6.2.swift", "app/Package.swift", "Sources/Kit/Package.swift", "Plugins/Kit/Package.swift",
                ]
            )
            #expect(Self.holds(.packageFile, paths) == ["Package.swift", "./Package.swift", "app/Package.swift", "Sources/Kit/Package.swift", "Plugins/Kit/Package.swift"])
            #expect(Self.holds(.rootManifest, paths) == ["Package.swift", "./Package.swift"])
            #expect(Self.holds(.projectOrRootManifest, paths) == ["Package.swift", "./Package.swift", "App.xcodeproj/project.pbxproj"])
            #expect(Self.holds(.atPackageRoot, paths) == ["Package.swift", "./Package.swift", "Package@swift-6.2.swift", "Package@swift-6.2.txt", "MyPackage.swift", "Kit.swift"])
        }

        @Test func `a manifest's condition asks nothing of a path without a name`() {
            #expect(Self.holds(.manifestFile, ["/", "."]) == [])
            #expect(Self.holds(.manifest, ["/"]) == [])
        }

        @Test func `a library is of a layer of the fleet, and a standard has namespaces`() {
            let path = ["Sources/Kit/Kit.swift"]
            for kind in ["atom", "standard", "composition", "extensions"] { #expect(Self.holds(.library, path, in: .init("kit", kind: kind)) == path, "\(kind)") }
            for kind in ["product", "", "control"] { #expect(Self.holds(.library, path, in: .init("kit", kind: kind)) == [], "\(kind)") }
            #expect(Self.holds(.library, path) == [])
            #expect(Self.holds(.standard, path, in: .init("kit", kind: "standard", namespaces: [])) == path)
            #expect(Self.holds(.standard, path, in: .init("kit", kind: "standard")) == [])
            #expect(Self.holds(.standard, path, in: .init("kit", kind: "atom", namespaces: [])) == [])
            #expect(Self.holds(.standard, path) == [])
        }

        @Test func `the title target has the words of its repository's name`() {
            let paths = ["Sources/IETF RFC 3986/A.swift", "Sources/ietf-rfc-3986/A.swift", "Sources/IETF RFC/A.swift", "Package.swift"]
            #expect(Self.holds(.titleTarget, paths, in: .init("ietf-rfc-3986", kind: "standard")) == ["Sources/IETF RFC 3986/A.swift", "Sources/ietf-rfc-3986/A.swift"])
            #expect(Self.holds(.titleTarget, paths) == [])
        }

        @Test func `a module of a database is told by its name`() {
            for module in ["SQL", "SQL_Schema", "SQLite", "SQLiteData", "PostgreSQL_Client", "ISO_9075", "StructuredQueriesCore", "Kit_SQL", "Kit_SQLite"] {
                #expect(Condition.sql(Lint.Place("A.swift", imports: ["Kit", module])), "\(module)")
            }
            for module in ["Kit", "MySQL", "SQLKit", "Kit_SQL_Feature"] { #expect(!Condition.sql(Lint.Place("A.swift", imports: [module])), "\(module)") }
        }
    }
#endif
