#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing
    import Text

    extension `Lint.Rule Tests` {
        @Suite
        struct `core import Tests` {
            @Test
            func `Foundation, a driver and the dependencies library in a core target are each flagged`() {
                let findings = Lint.Rule.`core import`.findings(
                    "import Interface\nimport Foundation\n#if canImport(SQLite)\nimport SQLite\n#endif\nimport Dependencies\n",
                    at: "Sources/Census Remote/Remote.swift"
                )
                #expect(findings.map(\.location.line) == [2, 4, 6])
                #expect(findings.first?.message.contains("`Census Remote` imports `Foundation`, Foundation") == true)
            }

            @Test
            func `Foundation in a Words target names unicode-cldr`() {
                let findings = Lint.Rule.`core import`.findings("import Foundation", at: "Sources/Census Words/Words.swift")
                #expect(findings.map(\.location.line) == [1])
                #expect(findings.first?.message.contains("formatted through unicode-cldr") == true)
                #expect(Lint.Rule.`core import`.findings("import Unicode_CLDR", at: "Sources/Census Words/Words.swift").isEmpty)
            }

            @Test
            func `an implementation target and a leaf may import Foundation`() {
                #expect(Lint.Rule.`core import`.findings("import Foundation", at: "Sources/Census Store/Store.swift").isEmpty)
                #expect(
                    Lint.Rule.`core import`.observation("import Foundation", at: "census-app/Sources/Census Words/W.swift")
                        .applicability == .inapplicable
                )
            }

            @Test
            func `a core target may import no system framework, server or C library`() {
                let observation = Lint.Rule.`core import`.observation(
                    """
                    import Foundation
                    import FoundationEssentials
                    import CoreFoundation
                    import Glibc
                    import Dispatch
                    import SwiftUI
                    import File_System
                    import Threads
                    import Kernel_Error
                    import Process
                    import SQLite
                    import NIOCore
                    import Hummingbird
                    import HTTP_Server
                    import AsyncHTTPClient
                    import Vapor
                    import Dependencies
                    import DependenciesMacros
                    import ComposableArchitecture
                    import Census
                    import struct Foundation.URL
                    #if canImport(Darwin)
                    import Darwin
                    #elseif X
                    #endif
                    """,
                    at: "Sources/Census Words/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, " a `Words` target imports no Foundation"),
                        (2, " a `Words` target imports no Foundation"),
                        (3, " a `Words` target imports no Foundation"),
                        (4, " a core target imports rule.codes packages only"),
                        (5, " a core target imports rule.codes packages only"),
                        (6, " a core target imports rule.codes packages only"),
                        (7, " a core target imports rule.codes packages only"),
                        (8, " a core target imports rule.codes packages only"),
                        (9, " a core target imports rule.codes packages only"),
                        (10, " a core target imports rule.codes packages only"),
                        (11, " a core target imports rule.codes packages only"),
                        (12, " a core target imports rule.codes packages only"),
                        (13, " a core target imports rule.codes packages only"),
                        (14, " a core target imports rule.codes packages only"),
                        (15, " a core target imports rule.codes packages only"),
                        (16, " a core target imports rule.codes packages only"),
                        (17, " a core target imports rule.codes packages only"),
                        (18, " a core target imports rule.codes packages only"),
                        (19, " a core target imports rule.codes packages only"),
                        (21, " a `Words` target imports no Foundation"),
                        (23, " a core target imports rule.codes packages only"),
                    ]) == []
                )
            }

            @Test
            func `a view may not import Foundation`() {
                let observation = Lint.Rule.`core import`.observation(
                    """
                    import Foundation
                    """,
                    at: "Sources/Census View/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, " a core target imports rule.codes packages only")
                    ]) == []
                )
            }

            @Test
            func `the imports of a shell are not measured`() {
                let observation = Lint.Rule.`core import`.observation(
                    """
                    import Foundation
                    """,
                    at: "Sources/Census Server/A.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }

            @Test
            func `the imports of a manifest are not measured`() {
                let observation = Lint.Rule.`core import`.observation(
                    """
                    import Foundation
                    """,
                    at: "Package.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }
        }
    }
#endif
