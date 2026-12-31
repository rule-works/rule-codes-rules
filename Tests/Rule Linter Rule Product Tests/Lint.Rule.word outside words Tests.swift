#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `word outside words Tests` {
            @Test
            func `words in Text and Label of a view are flagged`() {
                let findings = Lint.Rule.`word outside words`.findings(
                    """
                    import SwiftUI
                    struct Survey: View {
                        var body: some View {
                            Text("Ask a question")
                            Label("Archive", systemImage: "archivebox")
                            Text("\\(count)")
                            Text(words.title)
                        }
                    }
                    """,
                    at: "Sources/Census SwiftUI/Survey.swift"
                )
                #expect(findings.count == 2)
                #expect(findings.first?.message.contains("`Text(\"Ask a question\")`") == true)
            }

            @Test
            func `a file without SwiftUI is not judged`() {
                let observation = Lint.Rule.`word outside words`.observation(
                    "let text = Text(\"Ask\")",
                    at: "Sources/Census HTML/Page.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }

            @Test
            func `a literal that a person reads is flagged, and one without words is not`() {
                let observation = Lint.Rule.`word outside words`.observation(
                    #"""
                    #if os(iOS)
                    import SwiftUI
                    #endif
                    let a = Text("Hello")
                    let b = SwiftUI.Label("Hello", image: x)
                    let c = Button("Go") { x }
                    let d = view.navigationTitle("Hello").help("Help").padding("x")
                    let e = Text(verbatim: "Hello")
                    let f = Text("\(x)")
                    let g = Text("1 2")
                    let h = Text(words.hello)
                    let i = Kit.Text("Hello")
                    let j = Other("Hello")
                    let k = Text("Hello \(name)")
                    let l = Text()
                    let m = f()("Hello")
                    """#,
                    at: "Sources/Census SwiftUI/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (4, #"`Text("Hello")` in `Census SwiftUI` shows words of its own"#),
                        (5, #"`Label("Hello")` in `Census SwiftUI` shows words of its own"#),
                        (6, #"`Button("Go")` in `Census SwiftUI` shows words of its own"#),
                        (7, #"`.help("Help")` in `Census SwiftUI` shows words of its own"#),
                        (7, #"`.navigationTitle("Hello")` in `Census SwiftUI` shows words of its own"#),
                        (14, #"`Text("Hello \(name)")` in `Census SwiftUI` shows words of its own"#),
                    ]) == []
                )
            }

            @Test
            func `a file without the interface library shows no words`() {
                let observation = Lint.Rule.`word outside words`.observation(
                    """
                    let a = Text("Hello")
                    """,
                    at: "Sources/Census SwiftUI/A.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }

            @Test
            func `the words target holds the words`() {
                let observation = Lint.Rule.`word outside words`.observation(
                    """
                    import SwiftUI
                    let a = Text("Hello")
                    """,
                    at: "Sources/Census Words/A.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }
        }
    }
#endif
