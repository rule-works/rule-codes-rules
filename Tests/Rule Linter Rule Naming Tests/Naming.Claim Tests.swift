#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Package
    import Path
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite struct `Naming.Claim Tests` {
            static let claim = Package.Concept(Package.Name(_unchecked: "domain-name-system"))

            static func names(_ path: Swift::String) -> Swift::Bool {
                Naming.Claim.fileMessage(of: claim, path: Path::Path(stringLiteral: path)) != nil
            }

            @Test
            func `the claimed root is the first word of the first part of the file's name`() {
                for path in [
                    "Sources/D/DomainNameSystem.swift", "DomainNameSystem.Resolver.swift", "DomainNameSystem+Sendable.swift", "DomainNameSystem where A.B.swift", "DomainNameSystem Name.A.swift",
                ] {
                    #expect(Self.names(path), "\(path)")
                }
                for path in ["DomainNameSystem.md", "Other.swift", "Other.DomainNameSystem.swift", ".swift", "DomainNameSystem ResolverCache.swift", "+A.swift", "DomainName.swift"] {
                    #expect(!Self.names(path), "\(path)")
                }
            }

            @Test
            func `a clean file and another finding stay as they are`() {
                func count(_ source: Swift::String, file: Lint.Source.Name) -> Swift::Int {
                    Lint.Rule.`path name grammar`.`sparing claimed root`(Self.claim).observe(Lint.Source.parsed(from: source, file: file), .warning).findings.count
                }
                #expect(count("enum Zone {}", file: "Sources/Zone/Zone.swift") == 0)
                #expect(count("struct Fixture {}", file: "Sources/Zone/Domain.RandomNumberGenerator.swift") == 1)
            }
        }
    }
#endif
