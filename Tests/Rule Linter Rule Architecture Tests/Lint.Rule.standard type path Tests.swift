#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Architecture

    extension `Lint.Rule Tests` {
        @Suite
        struct `standard type path Tests` {
            static func found(_ source: Swift::String, expected: [Swift::String] = ["ISO", "9613", "1"], neighbours: Swift::Set<Swift::String> = []) -> [Swift::String] {
                var scan = `Standard Type Path`.Scan(expected: expected, neighbours: neighbours)
                scan.scan(Lint.Source.parsed(from: source).tree)
                return scan.findings.map { `Standard Type Path`.spelled($0.path) }
            }

            @Test(arguments: [
                ("extension ISO.`9613` { public enum `1` {} }", []), ("public enum ISO { enum `9613` { enum `1` { enum Other {} } } }", []),
                ("extension ISO { enum `9614` {} }", ["ISO.`9614`"]), ("extension iso { enum `9613` { enum Part {} } }", ["iso.`9613`.Part"]),
                ("enum Other { enum ISO {} }", []), ("extension [Int] { enum ISO {} }", []), ("print(1)\nfunc f() {}", []),
                ("#if A\nextension ISO { enum `9614` {} }\n#endif", ["ISO.`9614`"]), ("extension ISO {\n#if A\nenum `9614` {}\n#endif\n}", ["ISO.`9614`"]),
                ("extension ISO { enum A {}; enum B {} }\nextension ISO { enum C {} }", ["ISO.A"]),
            ])
            func `the first type off the standard's path is found, whatever the case of its letters`(source: Swift::String, paths: [Swift::String]) {
                #expect(Self.found(source) == paths)
            }

            @Test
            func `an extension of a type of another repository is passed over, and a declaration at its path is not`() {
                #expect(Self.found("extension ISO.`8824`.Null { enum Deep {} }", neighbours: ["iso-8824"]).isEmpty)
                #expect(Self.found("extension ISO.`8824` {}", neighbours: ["iso-8825"]) == ["ISO.`8824`"])
                #expect(Self.found("extension ISO { enum `8824` {} }", neighbours: ["iso-8824"]) == ["ISO.`8824`"])
            }

            @Test
            func `a path splits at each repository of the fleet that the name passes through`() {
                func expected(_ target: Swift::String, _ name: Swift::String, _ namespaces: Swift::Set<Swift::String>?) -> [Swift::String] {
                    `Standard Type Path`.expected(target: target, in: Lint.Place.Repository(name, kind: "standard", namespaces: namespaces))
                }
                #expect(expected("ISO 9613-1", "iso-9613-1", ["ISO", "iso-9613"]) == ["ISO", "9613", "1"])
                #expect(expected("ISO 9613-1", "iso-9613-1", ["iso", "iso-9613-1"]) == ["ISO", "96131"])
                #expect(expected("ISO 9613-1", "iso-9613-1", nil) == ["ISO96131"])
            }

            @Test
            func `the rule names the path the repository's name gives`() throws {
                let source = Lint.Source.parsed(from: "extension ISO { public enum `9614` {} }", file: "Sources/ISO 9613/ISO.9613.swift")
                let place = Lint.Place.Repository("iso-9613", kind: "standard", namespaces: ["iso"])
                let findings = Lint.Rule.`standard type path`.located(in: place).observe(source, .warning).findings
                #expect(findings.count == 1)
                #expect(findings.first?.message.contains("`iso-9613` declares `ISO.`9614``, but its path is `ISO.`9613``") == true)
                #expect(Lint.Rule.`standard type path`.observe(source, .warning).findings.isEmpty)
                let orphan = Lint.Place.Repository("iso-9613-1", kind: "standard", namespaces: ["iso"])
                let part = Lint.Source.parsed(from: "extension ISO { public enum `9614` {} }", file: "Sources/ISO 9613-1/ISO.9613.1.swift")
                #expect(Lint.Rule.`standard type path`.located(in: orphan).observe(part, .warning).applicability == .inapplicable)
                for outcome in Lint.Rule.`standard type path`.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }
        }
    }
#endif
