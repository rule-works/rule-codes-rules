#if Command
    import Lint
    import Lint_Place
    import Lint_Rule
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `string catalog Tests` {
            @Test
            func `every text of a catalog is flagged unless an intent of its folder writes it`() throws {
                let observation = try Lint.Rule.`string catalog`.observation(
                    """
                    let package = Package(name: "census-app")
                    """,
                    at: "Package.swift",
                    beside: [
                        "Sources/Census App/Localizable.xcstrings": #"""
                        { "sourceLanguage" : "en", "strings" : { "Hello" : { "localizations" : { "nl" : { "x" : [ "a", "b" ] } } }, "Open \"it\"" : {}, "Title" : { "comment" : "c" }, "Last\\" : {} }, "version" : "1.0" }
                        """#,
                        "Sources/Census App/InfoPlist.xcstrings": """
                        { "strings" : { "Name" : {} } }
                        """,
                        "Sources/Census App/AppShortcuts.xcstrings": """
                        { "strings" : { "Name" : {} } }
                        """,
                        "Sources/Census App/Empty.xcstrings": """
                        { "version" : "1.0" }
                        """,
                        "Sources/Census App/Cut.xcstrings": """
                        { "strings" : { "Cut" : { "a
                        """,
                        "Sources/Census App/Deep/Intent.swift": """
                        import AppIntents
                        let title = "Title"
                        let open = "Open
                        Hello"
                        """,
                        "Sources/Census App/Page.swift": """
                        let last = "Hello"
                        """,
                        "Sources/Census App/Torn.xcstrings": #"""
                        { "strings" : { "Torn\
                        """#,
                        "Sources/.build/Hidden.xcstrings": """
                        { "strings" : { "Hidden" : {} } }
                        """,
                    ]
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "`Cut` in `Sources/Census App/Cut.xcstrings` is no App Intents title"),
                        (1, "`Hello` in `Sources/Census App/Localizable.xcstrings` is no App Intents title"),
                        (1, #"`Open "it"` in `Sources/Census App/Localizable.xcstrings` is no App Intents title"#),
                        (1, #"`Last\` in `Sources/Census App/Localizable.xcstrings` is no App Intents title"#),
                        (1, #"`Torn\` in `Sources/Census App/Torn.xcstrings` is no App Intents title"#),
                    ]) == []
                )
            }

            @Test
            func `the catalog of a leaf is measured with the manifest of the leaf`() throws {
                let observation = try Lint.Rule.`string catalog`.observation(
                    """
                    let package = Package(name: "census-app")
                    """,
                    at: "app/Package.swift",
                    beside: [
                        "app/Sources/A.xcstrings": """
                        { "strings" : { "Hello" : {} } }
                        """
                    ]
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "`Hello` in `app/Sources/A.xcstrings` is no App Intents title")
                    ]) == []
                )
            }

            @Test
            func `catalogs are measured with the manifest only`() throws {
                let observation = try Lint.Rule.`string catalog`.observation(
                    """
                    let x = 1
                    """,
                    at: "Sources/A.swift",
                    beside: [:]
                )
                #expect(observation.applicability == .inapplicable)
            }

            @Test
            func `a package without sources has no catalog`() throws {
                let observation = try Lint.Rule.`string catalog`.observation(
                    """
                    let package = Package(name: "census-app")
                    """,
                    at: "Package.swift",
                    beside: [:]
                )
                #expect(observation.applicability == .applicable)
                #expect(observation.findings.map(\.message) == [])
            }

            @Test
            func `the controls hold`() {
                for outcome in Lint.Rule.`string catalog`.outcomes() {
                    #expect(outcome.holds, "\(outcome)")
                }
            }

            @Test
            func `the manifest of another toolchain is not measured`() {
                let observation = Lint.Rule.`string catalog`.observation(
                    """
                    let package = Package(name: "census-app")
                    """,
                    at: "Package@swift-6.0.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }
        }
    }
#endif
