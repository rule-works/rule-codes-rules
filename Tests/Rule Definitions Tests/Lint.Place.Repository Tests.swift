#if Command
    import Lint_Place
    import Rule_Definitions
    import Testing
    import Fleet_Policy

    @Suite struct `Lint.Place.Repository Tests` {
        @Test(arguments: [
            ("ietf-rfc-3986", ["ietf", "rfc", "3986"]), ("swift-Radix", ["radix"]), ("swift-ietf-rfc-3986", ["ietf", "rfc", "3986"]), ("json", ["json"]),
            ("apple-publications", ["apple"]), ("swiftly", ["swiftly"]), ("swift", ["swift"]),
        ])
        func `the words of a repository are those of its name, without the language and the publications`(name: Swift::String, words: [Swift::String]) {
            #expect(Lint.Place.Repository(name, kind: "standard").words == words)
        }

        @Test func `a part whose standard has no repository of its own is an orphan`() {
            func orphan(_ name: Swift::String, _ namespaces: Swift::Set<Swift::String>?) -> [Swift::String]? {
                Lint.Place.Repository(name, kind: "standard", namespaces: namespaces).orphan.map { [$0.family, $0.number] }
            }
            #expect(orphan("iso-9613-1", []) == ["iso-9613", "1"])
            #expect(orphan("iso-9613-1", ["ISO-9613"]) == nil)
            #expect(orphan("iso-9613-1", nil) == nil)
            #expect(orphan("iso-9613-1-2", ["iso-9613"]) == ["iso-9613-1", "2"])
            #expect(orphan("ietf-rfc-3986", []) == nil)
            #expect(orphan("iso-9613-part-1", []) == nil)
            #expect(orphan("3d-2d", []) == ["3d", "2d"])
        }
    }
#endif
