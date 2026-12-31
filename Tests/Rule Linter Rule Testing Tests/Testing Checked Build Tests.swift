#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Testing

    @Suite
    struct `Testing Checked Build Tests` {
        static let linux = `Testing Checked Build`(platform: "Linux", defaultsOnly: false, release: false)
        static let mac = `Testing Checked Build`(platform: "macOS", defaultsOnly: true, release: true)

        static func meets(_ build: `Testing Checked Build`, _ condition: Swift::String) -> Swift::Bool? {
            var parser = Parser(condition)
            return build.meets(ExprSyntax.parse(from: &parser), declared: ["Parser", "Extra"], defaults: ["Parser"])
        }

        @Test(
            arguments: [
                ("true", true, true), ("false", false, false), ("(true)", true, true), ("!DEBUG", false, true), ("DEBUG", true, false),
                ("Parser", true, true), ("Extra", true, false), ("UNKNOWN", nil, nil), ("!UNKNOWN", nil, nil),
                ("os(Linux)", true, false), ("os(macOS)", false, true), ("os(OSX)", false, true), ("os(iOS)", false, false),
                ("canImport(Glibc)", true, false), ("canImport(Darwin)", false, true), ("canImport(Kit)", nil, nil), ("canImport(Testing)", true, true),
                ("targetEnvironment(simulator)", false, false), ("swift(>=6.0)", nil, nil), ("hasFeature(Embedded)", nil, nil),
                ("Kit.flag", nil, nil), ("Kit.os(Linux)", nil, nil), ("canImport(Kit, _version: 1)", nil, nil),
            ] as [(Swift::String, Swift::Bool?, Swift::Bool?)]
        )
        func `a condition is met, not met or not known in each build`(condition: Swift::String, linux: Swift::Bool?, mac: Swift::Bool?) {
            #expect(Self.meets(Self.linux, condition) == linux)
            #expect(Self.meets(Self.mac, condition) == mac)
        }

        @Test(
            arguments: [
                ("true && true", true), ("true && false", false), ("false || true", true), ("false || false", false),
                ("true && UNKNOWN", nil), ("false && UNKNOWN", false), ("UNKNOWN || true", true), ("UNKNOWN || false", nil),
                ("false && true || true && true", true), ("true && false || false && true", false), ("1 < 2", nil), ("true && 1 < 2", nil),
            ] as [(Swift::String, Swift::Bool?)]
        )
        func `terms are joined as written, and an unknown one stays unknown where it decides`(condition: Swift::String, met: Swift::Bool?) {
            #expect(Self.meets(Self.linux, condition) == met)
        }
    }
#endif
