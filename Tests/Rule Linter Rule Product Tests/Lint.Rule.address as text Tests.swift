#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `address as text Tests` {
            @Test
            func `an own address as an action, a source and a joined link is flagged`() {
                let findings = Lint.Rule.`address as text`.findings(
                    """
                    let rename = form { fields }.attribute("action", "/account/passkey/rename")
                    let logo = img().attribute("src", "/style/logo.svg")
                    let item = HTML.a(href: .init(value: "/survey/\\(id)")) { title }
                    let signIn = HTML.a(href: .init(value: "/sign-in?" + query(context))) { words.signIn }
                    """,
                    at: "Sources/Identity HTML/Account.swift"
                )
                #expect(findings.count == 4)
            }

            @Test
            func `another site's address with a scheme passes`() {
                let findings = Lint.Rule.`address as text`.findings(
                    """
                    let fleet = HTML.a(href: .init(value: "https://rule.codes/repositories")) { words.fleet }
                    let mail = a(href: "mailto:help@example.com") { words.help }
                    let font = link { }.attribute("href", "//fonts.example.com/inter.css")
                    """,
                    at: "Sources/Identity HTML/Footer.swift"
                )
                #expect(findings.isEmpty)
            }

            @Test
            func `an address printed through the router passes`() {
                let findings = Lint.Rule.`address as text`.findings(
                    """
                    let rename = form { fields }.attribute("action", Route.renamePasskey.address)
                    let home = HTML.a(href: .init(value: Route.home.address)) { words.home }
                    let label = div { words.title }.attribute("title", "/ is the root")
                    """,
                    at: "Sources/Identity HTML/Account.swift"
                )
                #expect(findings.isEmpty)
            }

            @Test
            func `every control holds`() {
                for control in Lint.Rule.`address as text`.controls {
                    let observation = Lint.Rule.`address as text`.observation(control.source, at: control.path.portable)
                    #expect(observation.applicability == control.applicability, "\(control.id.underlying)")
                    #expect(observation.findings.count == control.expectation.count, "\(control.id.underlying)")
                }
            }

            @Test
            func `a literal path as the address of a link or an element is flagged, and an address that is computed is not`() {
                let observation = Lint.Rule.`address as text`.observation(
                    """
                    let a = HTML.a(href: "/home") { "x" }
                    let b = page.HTML.a(href: "/a/" + id) { "x" }
                    let c = a(href: Swift.String("/c")) { "x" }
                    let d = a(href: "//cdn.example") { "x" }
                    let e = a(href: flag ? "/x" : "/y") { "x" }
                    let f = a(href: base + "/x") { "x" }
                    let g = a(href: address) { "x" }
                    let h = a(name: "/x") { "x" }
                    let i = div.attribute("href", "/i").attribute("title", "/i").attribute("src", "a/b").attribute("action")
                    let j = link(href: "/j")
                    let k = a(href: "/k" + "") { "x" }
                    let l = a(href: "/l" - x) { "x" }
                    """,
                    at: "Sources/Census View/Page.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "`Census View` writes `/home` as the `href` of a link"),
                        (2, "`Census View` writes `/a/` as the `href` of a link"),
                        (3, "`Census View` writes `/c` as the `href` of a link"),
                        (9, "`Census View` writes `/i` as the `href` of an element"),
                        (11, "`Census View` writes `/k` as the `href` of a link"),
                    ]) == []
                )
            }

            @Test
            func `the address in a test is not measured`() {
                let observation = Lint.Rule.`address as text`.observation(
                    """
                    let a = HTML.a(href: "/home") { "x" }
                    """,
                    at: "Tests/Census View Tests/Page Tests.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }
        }
    }
#endif
