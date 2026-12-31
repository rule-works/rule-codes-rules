#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing
    import Text

    extension `Lint.Rule Tests` {
        @Suite
        struct `words value file Tests` {
            @Test
            func `the second language of a file is flagged and a file with one language is not`() {
                let findings = Lint.Rule.`words value file`.findings(
                    "extension Census.Words {\n    public static let english = Census.Words(all: \"All\")\n"
                        + "    public static var dutch: Self { .init(all: \"Alle\") }\n}",
                    at: "Sources/Census Words/Census.Words.english.swift"
                )
                #expect(findings.map(\.location.line) == [3])
                #expect(findings.first?.message.contains("`Census.Words.dutch.swift`") == true)
                #expect(
                    Lint.Rule.`words value file`.findings(
                        "extension Census.Words {\n    public static let english = Census.Words(all: \"All\")\n}",
                        at: "Sources/Census Words/Census.Words.english.swift"
                    ).isEmpty
                )
            }

            @Test
            func `a language beside the struct is flagged under every spelling of its value`() {
                let observation = Lint.Rule.`words value file`.observation(
                    """
                    extension Census { public struct Words { static let a = Self(x: 1); static let b: Words = x()
                     static let c = Census.Words.init(x: 1); static let d: [Words] = [a]; static let e = a; static var f: Self { .a }; static var g: Self { .init(x: 1) }
                     static let h = Other(x: 1); let i = Self(x: 1); static let (j, k) = (Self(x: 1), 1); static var l: Self { let y = 1; return .init(x: y) }; static let m = [1] } }
                    """,
                    at: "Sources/Census Words/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "`a` shares this file with the struct or with another language's texts; move it to `Census.Words.a.swift`"),
                        (1, "`b` shares this file with the struct or with another language's texts; move it to `Census.Words.b.swift`"),
                        (2, "`c` shares this file with the struct or with another language's texts; move it to `Census.Words.c.swift`"),
                        (2, "`g` shares this file with the struct or with another language's texts; move it to `Census.Words.g.swift`"),
                        (3, "`l` shares this file with the struct or with another language's texts; move it to `Census.Words.l.swift`"),
                    ]) == []
                )
            }

            @Test
            func `the first language may stay in its file, and the next is flagged`() {
                let observation = Lint.Rule.`words value file`.observation(
                    """
                    extension Census.Words { static let a = Self(x: 1); static let b = Self(x: 1); func n() { static let c = Self(x: 1) } }
                    extension Census.Other { static let d = Self(x: 1) }
                    enum Words { static let e = Self(x: 1) }
                    static let f = Self(x: 1)
                    extension Kit.Census.Words { static let g: Census.Words = x(); static let h: Kit.Census.Words = x(); static let i: Else.Words = x() }
                    """,
                    at: "Sources/Census Words/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "`b` shares this file with the struct or with another language's texts; move it to `Census.Words.b.swift`"),
                        (5, "`g` shares this file with the struct or with another language's texts; move it to `Kit.Census.Words.g.swift`"),
                        (5, "`h` shares this file with the struct or with another language's texts; move it to `Kit.Census.Words.h.swift`"),
                    ]) == []
                )
            }

            @Test
            func `words in a test are not measured`() {
                let observation = Lint.Rule.`words value file`.observation(
                    """
                    extension Census.Words { static let a = Self(x: 1); static let b = Self(x: 1) }
                    """,
                    at: "Tests/Census Words Tests/A.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }

            @Test
            func `the words of no product are not measured`() {
                let observation = Lint.Rule.`words value file`.observation(
                    """
                    struct Words { static let a = Self(x: 1); static let b = Self(x: 1) }
                    """,
                    at: "Sources/Census Words/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(observation.findings.map(\.message) == [])
            }
        }
    }
#endif
