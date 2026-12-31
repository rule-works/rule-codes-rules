#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `markup as text Tests` {
            @Test
            func `an svg literal and a closing tag are flagged, generics and comparisons are not`() {
                let findings = Lint.Rule.`markup as text`.findings(
                    """
                    let icon = "<svg viewBox=\\"0 0 16 16\\"></svg>"
                    let end = "text</p>"
                    let type = "Dictionary<String, Int>"
                    let compare = "a<b"
                    """,
                    at: "Sources/Census HTML/Icon.swift"
                )
                #expect(findings.count == 2)
            }

            @Test
            func `a selector with a property is CSS, braces of a format are not`() {
                let findings = Lint.Rule.`markup as text`.findings(
                    "let a = \"button:hover{color:red}\"\nlet b = \"{0} of {1}\"",
                    at: "Sources/Census HTML/Style.swift"
                )
                #expect(findings.count == 1)
            }

            @Test
            func `literals joined by a plus are read as one text, and nothing else is joined`() {
                let findings = Lint.Rule.`markup as text`.findings(
                    """
                    let a = "<p>x</" + "p>"
                    let b = "<p" + ">x</" + "p>"
                    let c = "<p>x</" == "p>"
                    let d = "<p>x</" + name + "p>"
                    let e = "a" + "b"
                    """,
                    at: "Sources/Census HTML/Icon.swift"
                )
                #expect(findings.map(\.location.line) == [1, 2])
            }

            @Test
            func `markup is flagged in every literal that is not text to search in`() {
                let observation = Lint.Rule.`markup as text`.observation(
                    #"""
                    let a = HTML.Raw("x")
                    let b = Kit.HTML.Raw("<p>x</p>")
                    let c = div.attribute("class", "x")
                    let d = div.attribute("class", name)
                    let e = div.attribute("id", "x")
                    let f = div.attribute("class")
                    let g = "<p>x</p>"
                    let h = "<p" + ">" + "x</p>"
                    let i = "<p>" + name + "</p>"
                    let j = "<br/>"
                    let k = "</p>"
                    let l = "<p>x"
                    let m = "<a href='x'>"
                    let n = "<a href>"
                    let o = "<a href='x'<"
                    let p = "<h1>x</h1>"
                    let q = "a < b"
                    let r = "<thing>x</thing>"
                    let s = "<p"
                    let t = "<p:x>"
                    let u = text.contains("<p>x</p>")
                    let v = text.append("<p>x</p>")
                    let w = text.replacing("x", with: "<p>x</p>")
                    let x = contains("<p>x</p>")
                    let y = "\(z)<li>\(z)</li>"
                    let z = "<1p>"
                    """#,
                    at: "Sources/Census View/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "`Census View` writes `HTML.Raw`"),
                        (2, "`Census View` writes `HTML.Raw`"),
                        (3, "`Census View` writes a class name as a literal string"),
                        (7, "`Census View` writes markup in a string literal"),
                        (8, "`Census View` writes markup in a string literal"),
                        (9, "`Census View` writes markup in a string literal"),
                        (10, "`Census View` writes markup in a string literal"),
                        (11, "`Census View` writes markup in a string literal"),
                        (13, "`Census View` writes markup in a string literal"),
                        (16, "`Census View` writes markup in a string literal"),
                        (22, "`Census View` writes markup in a string literal"),
                        (23, "`Census View` writes markup in a string literal"),
                        (24, "`Census View` writes markup in a string literal"),
                        (25, "`Census View` writes markup in a string literal"),
                    ]) == []
                )
            }

            @Test
            func `a style is flagged by its rule, and a text in braces is not`() {
                let observation = Lint.Rule.`markup as text`.observation(
                    #"""
                    let a = "@media print"
                    let b = "p { color: red }"
                    let c = "p{color:red}"
                    let d = "h1 { font-size : 1 }"
                    let e = "a:not(x) { color: red }"
                    let f = "a[x] {\n  color: red }"
                    let g = "* { color: red }"
                    let h = "{ color: red }"
                    let i = "- { color: red }"
                    let j = "p { Color: red }"
                    let k = "p { color red }"
                    let l = "p {"
                    let m = "p { color"
                    let n = "x { } y { color: red }"
                    """#,
                    at: "Sources/Census View/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "`Census View` writes CSS in a string literal"),
                        (2, "`Census View` writes CSS in a string literal"),
                        (3, "`Census View` writes CSS in a string literal"),
                        (4, "`Census View` writes CSS in a string literal"),
                        (5, "`Census View` writes CSS in a string literal"),
                        (7, "`Census View` writes CSS in a string literal"),
                        (14, "`Census View` writes CSS in a string literal"),
                    ]) == []
                )
            }

            @Test
            func `markup in a test is not measured`() {
                let observation = Lint.Rule.`markup as text`.observation(
                    """
                    let g = "<p>x</p>"
                    """,
                    at: "Tests/Census View Tests/A.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }
        }
    }
#endif
