#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite struct `Naming.Deprecated Tests` {
            static func lines(_ source: Swift::String, _ rule: Lint.Rule = Lint.Rule.`int public parameter`.`skipping deprecated`) -> [Swift::String] {
                rule.observe(Lint.Source.parsed(from: source, file: "Sources/X/File.swift"), .warning).findings.map { "\($0.location.line)" }
            }

            static let old = "@available(*, deprecated, message: \"use g\")"

            @Test
            func `what is deprecated everywhere is no longer judged, with all it holds`() {
                #expect(Self.lines("\(Self.old) public func f(a: Int) {}\npublic func g(a: Int) {}") == ["2"])
                #expect(Self.lines("\(Self.old) public struct S {\npublic func f(a: Int) {}\n}\npublic func g(a: Int) {}") == ["4"])
                #expect(Self.lines("\(Self.old) extension S {\npublic func f(a: Int) {}\n\(Self.old) public func g(a: Int) {}\n}").isEmpty)
                #expect(Self.lines("public func f(a: Int) {}\n\(Self.old) public func g(a: Int) {}\npublic func h(a: Int) {}") == ["1", "3"])
            }

            @Test(arguments: [
                "@available(macOS, deprecated)", "@available(*, unavailable)", "@available(macOS 13, *)", "@available(*)", "@inlinable", "@discardableResult @frozen", "",
            ])
            func `what is deprecated on one platform, or not at all, is judged`(attribute: Swift::String) {
                #expect(Self.lines("\(attribute) public func f(a: Int) {}") == ["1"], "\(attribute)")
            }

            @Test
            func `a list of rules skips it in each rule but the one that finds forwarders`() {
                let forwarder = Lint.Rule(
                    id: "forwarder",
                    default: .warning,
                    suppression: Lint.Rule.`int public parameter`.suppression,
                    definition: nil,
                    controls: [],
                    observe: Lint.Rule.`int public parameter`.observe
                )
                let rules = [Lint.Rule.Configuration.enable(.`int public parameter`), .enable(forwarder)].`skipping deprecated`
                #expect(rules.map(\.rule.id) == [Lint.Rule.`int public parameter`.id, "forwarder"])
                #expect(rules.map { Self.lines("\(Self.old) public func f(a: Int) {}", $0.rule).count } == [0, 1])
            }
        }
    }
#endif
