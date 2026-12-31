#if Command
    import Fleet
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Platform

    extension `Lint.Rule Tests` {
        @Suite
        struct `libc import in composition Tests` {
            static func observation(
                _ source: Swift::String,
                file: Swift::String = "Sources/Kit/A.swift",
                kind: Fleet.Kind? = .composition
            ) -> Lint.Rule.Observation {
                Lint.Rule.`libc import in composition`(in: .init(name: "kit", kind: kind))
                    .observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning)
            }

            @Test
            func `an import of a C library is flagged once in a composition, under each name`() {
                let source = "import Glibc\nimport Darwin.C\nimport Musl\nimport WinSDK\nimport ucrt\nimport Kit\nlet a = 1"
                #expect(Self.observation(source).findings.map(\.location.line) == [1, 2, 3, 4, 5])
            }

            @Test(arguments: [Fleet.Kind?.some(.composition), .atom, nil])
            func `the controls are those of the kind of package, and hold`(kind: Fleet.Kind?) {
                let rule = Lint.Rule.`libc import in composition`(in: .init(name: "kit", kind: kind))
                #expect(rule.controls.contains { $0.expectation.count > 0 } == (kind == .composition))
                for outcome in rule.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }

            @Test
            func `the shims, a file outside a target and another kind of package are not judged`() {
                #expect(Self.observation("import Glibc", file: "Sources/Kit Shims/A.swift").findings.isEmpty)
                #expect(Self.observation("import Glibc", file: "Tests/Kit Tests/A.swift").findings.isEmpty)
                #expect(Self.observation("import Glibc", kind: .atom).findings.isEmpty)
                #expect(Lint.Rule.`libc import in composition`.observe(Lint.Source.parsed(from: "import Glibc", file: "Sources/Kit/A.swift"), .warning).findings.isEmpty)
            }
        }
    }
#endif
