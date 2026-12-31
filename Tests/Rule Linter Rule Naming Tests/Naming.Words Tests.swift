#if Command
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite struct `Naming.Words Tests` {
            @Test
            func `a target's own title is what stands behind the publication in its folder`() {
                let words = Naming.Words(known: ["LinkedIn"], title: "workos", publication: ["rfc", "9110"])
                func title(_ path: Swift::String) -> Swift::String? { words.title(ofTargetAt: path) }
                #expect(title("Sources/RFC 9110 Field Types/A.swift") == "field")
                #expect(title("Sources/RFC 9110 Field Name/A.swift") == "fieldname")
                #expect(title("Sources/RFC 9110 Types/A.swift") == nil)
                #expect(title("Sources/RFC 9110/A.swift") == nil)
                #expect(title("Sources/RFC 9111 Field/A.swift") == nil)
                #expect(title("Sources/A.swift") == nil)
                #expect(title("Tests/RFC 9110 Field/A.swift") == nil)
                #expect(title("old/Sources/x/Sources/RFC 9110 Field/A.swift") == "field")
                #expect(Naming.Words(known: [], title: nil).title(ofTargetAt: "Sources/Field/A.swift") == nil)
            }

            @Test
            func `a word is known by itself, or folded as a title or the publication`() {
                let words = Naming.Words(known: ["LinkedIn"], title: "workos", publication: ["rfc", "9110"])
                #expect(words.contains("LinkedIn"))
                #expect(!words.contains("linkedin"))
                #expect(words.contains("WorkOS"))
                #expect(words.contains("RFC9110"))
                #expect(!words.contains("FieldName"))
                #expect(words.located(at: "Sources/RFC 9110 Field Name/A.swift").contains("FieldName"))
                #expect(!Naming.Words(known: [], title: nil).contains(""))
            }
        }
    }
#endif
