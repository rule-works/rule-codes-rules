#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Package
    import Path
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite
        struct `path name grammar Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`path name grammar Tests` {
        static func findings(
            in source: Swift::String,
            file: Swift::String
        ) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`path name grammar`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`path name grammar Tests`.Unit {
        @Test(arguments: [
            ("Sources/Amazon SecretsManager Types/Amazon.SecretsManager.Failure.swift", 0),
            ("Sources/Amazon SecretsManager Types/Generated/Amazon.SecretsManager.Types.01.swift", 0),
            ("Sources/Amazon SecretsManager Types/Amazon.SecretsManager.BatchGet.swift", 1),
            ("Sources/Amazon ManagerSecrets Types/Amazon.Failure.swift", 1),
        ])
        func `a publication's title is one word in a file name and a directory, another compound is not`(file: Swift::String, findings: Swift::Int) {
            let rule = Lint.Rule.`path name grammar`(words: [], title: "secretsmanager")
            let parsed = Lint.Source.parsed(from: "extension Amazon.SecretsManager { public enum Failure {} }", file: Lint.Source.Name(file))
            #expect(rule.observe(parsed, .warning).findings.count == findings)
        }

        @Test
        func `a namespace that is a publication's title is no compound type name`() {
            let source = "extension Amazon { public enum SecretsManager { public enum BatchGet {} } }"
            let parsed = Lint.Source.parsed(from: source, file: "Sources/Amazon SecretsManager Types/Amazon.SecretsManager.swift")
            #expect(Lint.Rule.`compound type name`(words: [], title: "secretsmanager").observe(parsed, .warning).findings.count == 1)
            #expect(Lint.Rule.`compound type name`.observe(parsed, .warning).findings.count == 2)
        }

        @Test(arguments: [
            ("Sources/Amazon Selling Partner Catalog Items Types/Amazon.SellingPartner.CatalogItems.swift", 0),
            ("Sources/Amazon Selling Partner Catalog Items Types/Generated/Amazon.SellingPartner.CatalogItems.Types.001.swift", 0),
            ("Sources/Amazon Selling Partner Catalog Items/Amazon.SellingPartner.CatalogItems.client.swift", 0),
            ("Sources/Amazon Selling Partner Catalog Items Types/Amazon.SellingPartner.ProductFees.swift", 1),
            ("Sources/Other Selling Partner Catalog Items Types/Amazon.SellingPartner.CatalogItems.swift", 1),
        ])
        func `the joined words of a file's own target, after the publication, are one word in its name`(file: Swift::String, findings: Swift::Int) {
            let rule = Lint.Rule.`path name grammar`(words: [], title: "sellingpartner", publication: ["amazon", "selling", "partner"])
            let parsed = Lint.Source.parsed(from: "extension Amazon { public enum Failure {} }", file: Lint.Source.Name(file))
            #expect(rule.observe(parsed, .warning).findings.count == findings)
        }

        @Test
        func `a namespace named by its own target is no compound type name, another compound and a type with cases are`() {
            let rule = Lint.Rule.`compound type name`(words: [], publication: ["amazon", "selling", "partner"])
            func count(_ source: Swift::String, in folder: Swift::String) -> Swift::Int {
                rule.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name("Sources/\(folder)/A.swift")), .warning).findings.count
            }
            let namespace = "public enum APlusContent {}"
            #expect(count(namespace, in: "Amazon Selling Partner A Plus Content Types") == 0)
            #expect(count(namespace, in: "Amazon Selling Partner A Plus Content") == 0)
            #expect(count(namespace, in: "Amazon Selling Partner Catalog Items Types") == 1)
            #expect(count("public enum ProductFees {}", in: "Amazon Selling Partner A Plus Content Types") == 1)
            #expect(count("public enum APlusContent { case one }", in: "Amazon Selling Partner A Plus Content Types") == 1)
            #expect(count("public struct APlusContent {}", in: "Amazon Selling Partner A Plus Content Types") == 1)
        }

        @Test
        func `a target named for a publication's title is no concatenated name`() {
            let source = "let package = Package(name: \"amazon-secrets-manager\", targets: [.target(name: \"Amazon SecretsManager Types\")])"
            let parsed = Lint.Source.parsed(from: source, file: "Package.swift")
            #expect(Lint.Rule.`manifest naming grammar`(words: [], title: "secretsmanager").observe(parsed, .warning).findings.isEmpty)
            #expect(Lint.Rule.`manifest naming grammar`.observe(parsed, .warning).findings.count == 1)
        }

        @Test
        func `the publisher's own name is one word where nothing else is left of the repository's name`() {
            let publication = ["mercadopago"]
            let file = "Sources/Mercado Pago Types/MercadoPago.Payouts.swift"
            let declared = Lint.Source.parsed(from: "extension MercadoPago { public enum Payouts {} }", file: Lint.Source.Name(file))
            #expect(Lint.Rule.`path name grammar`(words: [], publication: publication).observe(declared, .warning).findings.isEmpty)
            #expect(Lint.Rule.`path name grammar`.observe(declared, .warning).findings.count == 1)

            let namespace = Lint.Source.parsed(from: "public enum MercadoPago {}", file: Lint.Source.Name(file))
            #expect(Lint.Rule.`compound type name`(words: [], publication: publication).observe(namespace, .warning).findings.isEmpty)
            #expect(Lint.Rule.`compound type name`.observe(namespace, .warning).findings.count == 1)

            let source = "let package = Package(name: \"mercadopago-api\", targets: [.target(name: \"MercadoPago Types\")])"
            let manifest = Lint.Source.parsed(from: source, file: "Package.swift")
            #expect(Lint.Rule.`manifest naming grammar`(words: [], publication: publication).observe(manifest, .warning).findings.isEmpty)
            #expect(Lint.Rule.`manifest naming grammar`.observe(manifest, .warning).findings.count == 1)
        }

        @Test(arguments: [
            ("extension Amazon.SellingPartner.APlusContent.API { public enum Laws {} }", "APlusContent.API.Laws", 0),
            ("extension Amazon.SellingPartner.ProductFees.API { public enum Laws {} }", "ProductFees.API.Laws", 1),
            ("extension Amazon.SellingPartner { public enum APlusContent {} }", "APlusContent.Reader", 1),
        ])
        func `another target's title is one word in a file that extends its namespace, and in no other`(
            source: Swift::String,
            name: Swift::String,
            findings: Swift::Int
        ) {
            let file = "Sources/Amazon Selling Partner Test Support/Amazon.SellingPartner.\(name).swift"
            var index = Lint.Source.Index()
            index.imports[Path::Path(stringLiteral: file)] = []
            index.imports["Sources/Amazon Selling Partner A Plus Content Types/Amazon.SellingPartner.APlusContent.swift"] = []
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file), path: Path::Path(stringLiteral: file), index: index)
            let rule = Lint.Rule.`path name grammar`(words: [], title: "sellingpartner", publication: ["amazon", "selling", "partner"])
            #expect(rule.observe(parsed, .warning).findings.count == findings)
        }

        @Test(arguments: [
            ("extension Google.Drive.API.Files.GenerateIds { public enum Laws {} }", ["google"], 0),
            ("extension Google.Drive.API.Files.ListLabels { public enum Laws {} }", ["google"], 1),
            ("extension Google.Drive.API.Files { public enum GenerateIds {} }", ["google"], 1),
            ("extension Google.Drive.API.Files.GenerateIds { public enum Laws {} }", [], 1),
        ])
        func `an interface's declared type is not judged again by the name of a file that only extends it`(
            source: Swift::String,
            publication: [Swift::String],
            findings: Swift::Int
        ) {
            let name = source.contains("ListLabels") ? "ListLabels.Laws" : source.contains("{ public enum GenerateIds") ? "GenerateIds.Reader" : "GenerateIds.Laws"
            let file = "Sources/Google Drive Test Support/Google.Drive.API.Files.\(name).swift"
            var index = Lint.Source.Index()
            index.kinds["GenerateIds"] = [.`struct`]
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file), path: Path::Path(stringLiteral: file), index: index)
            let rule = Lint.Rule.`path name grammar`(words: [], title: "drive", publication: publication)
            #expect(rule.observe(parsed, .warning).findings.count == findings)
        }

        @Test(arguments: [
            ("Amazon Login Selling Partner Failure", 0),
            ("Amazon Login Selling Failure", 1),
            ("Amazon Login Partner Selling Failure", 1),
        ])
        func `a title that consecutive words of a target's name spell is one word where its namespace is extended`(
            target: Swift::String,
            findings: Swift::Int
        ) {
            let file = "Sources/\(target)/Amazon.SellingPartner.Failure.swift"
            var index = Lint.Source.Index()
            index.imports[Path::Path(stringLiteral: file)] = []
            let source = "extension Amazon.SellingPartner { public enum Failure {} }"
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file), path: Path::Path(stringLiteral: file), index: index)
            let rule = Lint.Rule.`path name grammar`(words: [], title: "login", publication: ["amazon"])
            #expect(rule.observe(parsed, .warning).findings.count == findings)
        }

        @Test
        func `concatenated directory under Sources is flagged`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Command {}",
                file: "Sources/RuleArchitectureCLI/Command.swift"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.identifier == "path name grammar")
            #expect(findings.first?.message.contains("RuleArchitectureCLI") == true)
        }

        @Test(arguments: ["Sources/CommonMark/CommonMark.Parser.swift", "Sources/Apple DocC/Apple.DocC.swift"])
        func `a directory named with a brand token is not flagged`(file: Swift::String) {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(in: "enum Probe {}", file: file)
            #expect(findings.isEmpty)
        }

        @Test
        func `concatenated directory under Tests is flagged`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Probe {}",
                file: "Tests/RuleApplicationTests/Probe.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `concatenated basename segment naming a type declared elsewhere is flagged`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "extension RuleArchitectureCLI { struct Command {} }",
                file: "Sources/Rule Application/RuleArchitectureCLI.Command.swift"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("file name segment") == true)
        }

        @Test
        func `a repeated compound segment is reported once`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "extension PaymentMethods { struct PaymentMethods {} }",
                file: "Sources/Payments/PaymentMethods.PaymentMethods.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `file named after the escaped type path it declares is left to compound type name`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "extension ISO.`8825` { public enum EncodingRules {} }",
                file: "Sources/ISO 8825/ISO.8825.EncodingRules.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `file named after the escaped test suite it declares is left to compound type name`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "enum `ISO.8824.GeneralizedTime Tests` {}",
                file: "Tests/ISO 8825 Tests/ISO.8824.GeneralizedTime Tests.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `file named after the compound type it declares is left to compound type name`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct PaymentMethods {}",
                file: "Sources/Payments/PaymentMethods.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `spaced directory and dotted basename are permitted`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "extension Rule { struct Application {} }",
                file: "Sources/Rule Application/Rule.Application.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `spaced test target directory with Tests suffix is permitted`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Probe {}",
                file: "Tests/Rule Linter Rule Naming Tests/Probe.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `multi word spaced directory is permitted`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct CLI {}",
                file: "Sources/Rule Architecture CLI/CLI.swift"
            )
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`path name grammar Tests`.`Edge Case` {
        @Test
        func `bare filename without a directory is out of surface`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Fixture {}",
                file: "Fixture.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `docc catalogue directory is exempt`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Snippet {}",
                file: "Sources/Rule Application/RuleApplication.docc/Snippet.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `canonical dot snapshots directory is exempt`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Fixture {}",
                file: "Tests/Rule Application Snapshot Tests/.snapshots/Fixture.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `legacy snapshots directory is flagged`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Fixture {}",
                file: "Tests/Rule Application Snapshot Tests/__Snapshots__/Fixture.swift"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.identifier == "path name grammar")
            #expect(findings.first?.message.contains(".snapshots") == true)
        }

        @Test
        func `snapshot directory case near miss is flagged`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Fixture {}",
                file: "Tests/Rule Application Snapshot Tests/.Snapshots/Fixture.swift"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains(".Snapshots") == true)
        }

        @Test
        func `nested test package path is covered after its Tests root`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Probe {}",
                file: "swift-example/Tests/ExampleSnapshotTests/Probe.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `file outside Sources and Tests is out of surface`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct FooBar {}",
                file: "Plugins/BadPluginName/Plugin.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `extension only file with descriptive basename is recorded residue`() {
            let source = """
                import SwiftSyntax
                extension Lint.Rule {
                  public static let example = 1
                }
                internal final class NamingExampleVisitor: SyntaxVisitor {}
                """
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: source,
                file: "Sources/Rule Linter Rule Naming/Lint.Rule.Naming.CompoundType.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `conformance suffix after plus is not policed`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "extension Array { struct Dynamic {} }",
                file: "Sources/Collections/Array.Dynamic+CustomStringConvertible.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `brand token directory is exempt through the shared predicate`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Client {}",
                file: "Sources/GitHub Client/Client.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `mismatched but grammatical basename is 006's surface not this rule's`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Right {}",
                file: "Sources/Rule Application/Wrong.swift"
            )
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`path name grammar Tests`.`Edge Case` {
        @Test
        func `a framework name is concatenated unless the rule is given it`() {
            let parsed = Lint.Source.parsed(from: "struct A {}", file: "Sources/Reader ZebraKit/A.swift")
            #expect(!Lint.Rule.`path name grammar`.observe(parsed, .warning).findings.isEmpty)
            #expect(Lint.Rule.`path name grammar`(words: ["ZebraKit"]).observe(parsed, .warning).findings.isEmpty)
        }

        @Test
        func `a given word run into another word is still concatenated`() {
            let parsed = Lint.Source.parsed(from: "struct A {}", file: "Sources/ReaderSwiftUI/A.swift")
            #expect(!Lint.Rule.`path name grammar`(words: ["SwiftUI"]).observe(parsed, .warning).findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`path name grammar Tests`.`Edge Case` {
        @Test(arguments: [
            "Tests/Random Tests/Swift.RandomNumberGenerator Tests.swift",
            "Tests/Collection Tests/Swift.ArraySlice Tests.swift",
            "Sources/Random/Swift.SystemRandomNumberGenerator.swift",
        ])
        func `the segment after Swift names a standard library type and reads as one word`(file: Swift::String) {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(in: "struct Fixture {}", file: file)
            #expect(findings.isEmpty, "\(file)")
        }

        @Test(arguments: [
            "Tests/Random Tests/RandomNumberGenerator Tests.swift",
            "Tests/Random Tests/Swift.Array.RandomNumberGenerator Tests.swift",
            "Tests/Random Tests/Domain.RandomNumberGenerator Tests.swift",
        ])
        func `a compound segment that does not follow Swift is still flagged`(file: Swift::String) {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(in: "struct Fixture {}", file: file)
            #expect(findings.count == 1, "\(file)")
        }
    }

    extension `Lint.Rule Tests`.`path name grammar Tests`.`Edge Case` {
        @Test
        func `a file name may start with the spelled-out root a package's name claims`() {
            let rule = Lint.Rule.`path name grammar`.`sparing claimed root`(Package.Concept(Package.Name(_unchecked: "domain-name-system")))
            let extending = "extension DomainNameSystem { public enum Resolver {} }"
            let root = Lint.Source.parsed(from: extending, file: "Sources/Domain Name System/DomainNameSystem.Resolver.swift")
            #expect(rule.observe(root, .warning).findings.isEmpty)
            let later = Lint.Source.parsed(from: extending, file: "Sources/Domain Name System/DomainNameSystem.ResolverCache.swift")
            #expect(rule.observe(later, .warning).findings.count == 1)
            let runInto = Lint.Source.parsed(from: extending, file: "Sources/Domain Name System/DomainNameSystemResolver.swift")
            #expect(rule.observe(runInto, .warning).findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`path name grammar Tests`.Unit {
        @Test(arguments: ["MessagePack", "LinkedIn", "DynamoDB", "WorkOS", "CloudWatch"])
        func `a publisher's brand token names a module folder and a file`(brand: Swift::String) {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "public enum \(brand) {}",
                file: "Sources/\(brand) HTTP Client/\(brand).swift"
            )
            #expect(findings.isEmpty, "\(brand)")
        }
    }

    extension `Lint.Rule Tests`.`path name grammar Tests`.`Edge Case` {
        @Test(arguments: ["Clock QuartzCore", "Clock Quartz Core", "Picture SwiftUI"])
        func `a platform adapter target directory`(name: Swift::String) {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "enum Probe {}",
                file: "Sources/\(name)/Probe.swift"
            )
            #expect(findings.count == (name == "Clock QuartzCore" ? 1 : 0))
        }
    }

    extension `Lint.Rule Tests`.`path name grammar Tests`.`Edge Case` {
        @Test(arguments: [
            ("Clip.BlockQuote.Element Tests", "Clip.BlockQuote.Element", 0),
            ("Clip.BlockQuote.Element+Clip.View Tests", "Clip.BlockQuote.Element+Clip.View", 0),
            ("Clip.BlockQuote.Element Tests", "Clip.Quote", 1),
        ])
        func `a test file may spell the name of the source file it tests`(test: Swift::String, source: Swift::String, count: Swift::Int) {
            let tested = "@Suite struct `\(test)` {}"
            let file = "Tests/Fixture Tests/\(test).swift"
            let control = Lint.Rule.Control(
                id: "probe",
                source: tested,
                path: Path::Path(stringLiteral: file),
                expectation: .clean,
                files: [Path::Path(stringLiteral: "Sources/Fixture/\(source).swift"): "extension Clip {}"]
            )
            let parsed = Lint.Source.parsed(
                from: tested,
                file: Lint.Source.Name(file),
                path: Path::Path(stringLiteral: file),
                index: control.index(tree: Parser.parse(source: tested)) { Parser.parse(source: $0) }
            )
            #expect(Lint.Rule.`path name grammar`.observe(parsed, .warning).findings.count == count, "\(test)")
        }
    }

    extension `Lint.Rule Tests`.`path name grammar Tests`.`Edge Case` {
        static func messages(_ file: Swift::String, _ source: Swift::String = "extension A { struct B {} }") -> [Swift::String] {
            `Lint.Rule Tests`.`path name grammar Tests`.findings(in: source, file: file).map(\.message)
        }

        @Test func `a file named with dots alone, after a type of that name, is read to its end`() {
            #expect(Self.messages("Sources/A/..swift", "struct `.` {}").isEmpty)
        }

        @Test func `a folder is reported once, with each of its concatenated words`() throws {
            #expect(Self.messages("Sources/FooBar/FooBar/A.B.swift").count == 1)
            let one = try #require(Self.messages("Sources/FooBar Baz/A.B.swift").first)
            #expect(one.contains("word 'FooBar'"))
            let two = try #require(Self.messages("Sources/FooBar BazQux/A.B.swift").first)
            #expect(two.contains("words 'FooBar', 'BazQux'"))
        }

        @Test(arguments: [
            ("Sources/A/FooBar where X == Y.swift", 1), ("Sources/A/A.B where FooBar == Y.swift", 0), ("Sources/A/A.B+FooBar.swift", 0),
            ("Sources/A/Swift.FooBar.swift", 0), ("Sources/A/FooBar.txt", 0), ("Sources/FooBar.swift", 1), ("Sources/A/Sources/A.B.swift", 0),
        ])
        func `the words of a file name up to its condition or its addition are read`(file: Swift::String, count: Swift::Int) {
            #expect(Self.messages(file).count == count)
        }

        @Test func `a class that extends a syntax visitor gives its file no name to follow`() {
            #expect(Self.messages("Sources/A/FooBar.swift", "final class Walk: SyntaxVisitor {}").isEmpty)
            #expect(Self.messages("Sources/A/FooBar.swift", "final class Walk {}").count == 1)
            #expect(Self.messages("Sources/A/FooBar.swift", "extension A { final class Walk: SyntaxVisitor {} }").isEmpty)
            #expect(Self.messages("Sources/A/FooBar.swift", "let a = 1\nprint(a)").isEmpty)
        }

        @Test func `the examples of both rules hold`() {
            for rule in [Lint.Rule.`path name grammar`, Lint.Rule.`path name grammar of directories`] {
                for outcome in rule.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }
        }

        @Test func `the rule of directories alone reads no file name`() {
            let source = Lint.Source.parsed(from: "struct A {}", file: "Sources/FooBar/BazQux.swift")
            #expect(Lint.Rule.`path name grammar of directories`.observe(source, .warning).findings.count == 1)
        }

        @Test(arguments: [
            ("Tests/A Tests/FooBar Tests.swift", "Sources/A/FooBar.swift", 0), ("Tests/A Tests/FooBar Tests.swift", "Tests/A/FooBar.swift", 1),
            ("Tests/A Tests/FooBar Tests.swift", "Sources/A/XFooBar.swift", 1), ("Tests/A Tests/FooBarTested.swift", "Sources/A/FooBar.swift", 1),
            ("Sources/A/FooBar Tests.swift", "Sources/B/FooBar.swift", 1),
            ("Tests/A Tests/FooBar Tests.swift", "Tests/Support/FooBar.swift", 0),
        ])
        func `only a test file takes the name of a source file`(file: Swift::String, other: Swift::String, count: Swift::Int) {
            let source = "struct Probe {}"
            let control = Lint.Rule.Control(
                id: "probe",
                source: source,
                path: Path::Path(stringLiteral: file),
                expectation: .clean,
                files: [Path::Path(stringLiteral: other): "extension Clip {}"]
            )
            let parsed = Lint.Source.parsed(
                from: source,
                file: Lint.Source.Name(file),
                path: Path::Path(stringLiteral: file),
                index: control.index(tree: Parser.parse(source: source)) { Parser.parse(source: $0) }
            )
            #expect(Lint.Rule.`path name grammar`.observe(parsed, .warning).findings.count == count)
        }
    }
#endif
