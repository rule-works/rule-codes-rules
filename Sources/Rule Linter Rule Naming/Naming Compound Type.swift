#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `compound type name` = Lint.Rule.`compound type name`(words: [])

        public static func `compound type name`(
            words known: Swift::Set<Swift::String>,
            title: Swift::String? = nil,
            publication: [Swift::String] = []
        ) -> Lint.Rule {
            let unlocated = Naming.Words(known: known, title: title, publication: publication)
            return Lint.Rule(.`compound type name`) { source in
                guard !Lint.Rule.Scope.File.isManifest(source.path) else { return [] }
                let words = unlocated.located(at: source.path)
                return Lint.Syntax.collect(DeclSyntax.self, in: source.tree).compactMap { declaration in
                    guard let name = `Naming Compound Type`.flaggedName(declaration, words: `Naming Compound Type`.isNamespace(declaration) ? words : unlocated) else { return nil }
                    guard `Naming Compound Type`.isTopLevel(Syntax(declaration)) else { return Lint.Rule.Site(name) }
                    return Lint.Rule.Site(name, case: "top level")
                }
            }
        }
    }

    private let namingCompoundTypeStdlibMethodMirrorCitations: [Swift::String: Swift::String] = [
        "CompactMap": "Swift.Sequence.compactMap(_:) / Swift.Optional.compactMap(_:)",
        "FlatMap": "Swift.Sequence.flatMap(_:) / Swift.Optional.flatMap(_:)",
        "ForEach": "Swift.Sequence.forEach(_:)",
        "AllSatisfy": "Swift.Sequence.allSatisfy(_:)",
    ]

    internal let namingCompoundTypeBrandTokenCitations: [Swift::String: Swift::String] = [
        "GitHub":
            "github.com brand orthography — ecosystem canonical `GitHub.Owner.ID` (github)",
        "OAuth": "RFC 6749 (The OAuth 2.0 Authorization Framework) — spec's own token spelling",
        "IPv4": "RFC 791 — protocol-version orthography (`IPv4.Address`, swift-rfc-791)",
        "IPv6": "RFC 8200 — protocol-version orthography",
        "PostgreSQL": "postgresql.org brand orthography",
        "SQLite": "sqlite.org brand orthography",
        "QStash": "upstash.com brand orthography — a product under `Upstash` (upstash)",
        "WordPress": "wordpress.org brand orthography — `WordPress.API` (wordpress)",
        "OpenAI": "openai.com brand orthography — `OpenAI.Chat.Completions` (openai-com-chat-completions)",
        "CloudKit": "Apple framework name (developer.apple.com/documentation/cloudkit)",
        "AppKit": "Apple framework or module name",
        "UIKit": "Apple framework or module name",
        "WebKit": "Apple framework or module name",
        "SwiftUI": "Apple framework or module name",
        "SwiftData": "Apple framework or module name",
        "CoreData": "Apple framework or module name",
        "CoreGraphics": "Apple framework or module name",
        "CoreText": "Apple framework or module name",
        "CoreImage": "Apple framework or module name",
        "CoreVideo": "Apple framework or module name",
        "CoreMedia": "Apple framework or module name",
        "CoreAudio": "Apple framework or module name",
        "CoreML": "Apple framework or module name",
        "CoreLocation": "Apple framework or module name",
        "CoreBluetooth": "Apple framework or module name",
        "CoreSpotlight": "Apple framework or module name",
        "CoreServices": "Apple framework or module name",
        "CoreFoundation": "Apple framework or module name",
        "MetalKit": "Apple framework or module name",
        "ScreenCaptureKit": "Apple framework or module name",
        "AVFoundation": "Apple framework or module name",
        "AVKit": "Apple framework or module name",
        "StoreKit": "Apple framework or module name",
        "MapKit": "Apple framework or module name",
        "PDFKit": "Apple framework or module name",
        "GameKit": "Apple framework or module name",
        "ARKit": "Apple framework or module name",
        "RealityKit": "Apple framework or module name",
        "WidgetKit": "Apple framework or module name",
        "HealthKit": "Apple framework or module name",
        "HomeKit": "Apple framework or module name",
        "SpriteKit": "Apple framework or module name",
        "SceneKit": "Apple framework or module name",
        "CryptoKit": "Apple framework or module name",
        "PhotosUI": "Apple framework or module name",
        "EventKit": "Apple framework or module name",
        "WatchKit": "Apple framework or module name",
        "AppIntents": "Apple framework or module name",
        "FoundationModels": "Apple framework or module name",
        "FoundationEssentials": "Apple framework or module name",
        "FoundationInternationalization": "Apple framework or module name",
        "WebAuthn": "W3C Web Authentication — the specification's own short name",
        "WebAssembly": "W3C WebAssembly — the specification's own name",
        "WebGPU": "W3C WebGPU — the specification's own name",
        "WebGL": "Khronos WebGL — the specification's own name",
        "WebRTC": "W3C WebRTC — the specification's own name",
        "WebSocket": "RFC 6455 (The WebSocket Protocol) — the specification's own spelling",
        "WebVTT": "W3C WebVTT — the specification's own name",
        "JavaScript": "the language's own name",
        "TypeScript": "the language's own name",
        "ECMAScript": "ECMA-262 — the specification's own name",
        "PostScript": "Adobe PostScript — the language's own name",
        "OpenType": "ISO/IEC 14496-22 OpenType — the format's own name",
        "TrueType": "Apple TrueType — the format's own name",
        "GraphQL": "GraphQL specification — the language's own name",
        "OpenAPI": "OpenAPI Specification — the specification's own name",
        "OpenID": "OpenID Foundation (openid.net) — the specifications' own spelling, `OpenID.Connect` (openid)",
        "SwiftLint": "realm/SwiftLint — the tool's own name",
        "SwiftPM": "Swift Package Manager — the tool's own short name",
        "SwiftSyntax": "swiftlang/swift-syntax — the module's own name",
        "MySQL": "mysql.com brand orthography",
        "MessagePack": "msgpack.org brand orthography — `MessagePack` (messagepack)",
        "LinkedIn": "linkedin.com brand orthography — `LinkedIn` (linkedin)",
        "OneSignal": "onesignal.com brand orthography — `OneSignal` (rule-interfaces/onesignal-api)",
        "ElevenLabs": "elevenlabs.io brand orthography — `ElevenLabs` (rule-interfaces/elevenlabs-api)",
        "EdgeGrid": "Akamai's EdgeGrid authentication — techdocs.akamai.com, the scheme's own name (rule-codes/akamai-edgegrid)",
        "LangSmith": "docs.langchain.com/langsmith — LangChain's product name (rule-interfaces/langsmith-api)",
        "PayPal": "paypal.com brand orthography — `PayPal` (rule-interfaces/paypal-api)",
        "SendGrid": "Twilio SendGrid, twilio.com/docs/sendgrid — the product's own name (rule-interfaces/twilio-sendgrid)",
        "OpenRouter": "openrouter.ai brand orthography — `OpenRouter` (rule-interfaces/openrouter-api)",
        "YouTube": "youtube.com brand orthography — `Google.YouTube.API` (google)",
        "WorkOS": "workos.com brand orthography — `WorkOS` (rule-interfaces/workos-api)",
        "DynamoDB": "aws.amazon.com/dynamodb, as AWS spells the service name — `Amazon.DynamoDB` (rule-interfaces/amazon-dynamodb)",
        "CloudWatch": "aws.amazon.com/cloudwatch, as AWS spells the service name (rule-interfaces/amazon-cloudwatch-logs)",
        "CommonMark": "spec.commonmark.org (CommonMark Spec) — the specification's own name",
        "TikTok": "tiktok.com brand orthography — `TikTok` (tiktok-publications)",
        "DocC": "swiftlang/swift-docc (Swift-DocC) — the tool's own name",
        "XUnit": "xUnit, the test-report format of `swift test --xunit-output` — the format's own name",
    ]

    internal enum `Naming Compound Type` {
    }

    internal func namingWordIsCompound(_ name: Swift::String, words: Naming.Words) -> Bool {
        guard name.first?.isUppercase == true, !name.contains("_"), !words.contains(name),
            namingCompoundTypeStdlibMethodMirrorCitations[name] == nil, namingCompoundTypeBrandTokenCitations[name] == nil
        else { return false }
        var rest = name[...]
        var previous = rest.popFirst()
        while let character = rest.popFirst() {
            if namingStartsWord(character, after: previous, before: rest.first) { return true }
            previous = character
        }
        return false
    }

    package func spaced(_ name: Swift::String) -> Swift::String {
        guard namingWordIsCompound(name, words: []) else { return name }
        var words = ""
        var rest = name[...]
        while let character = rest.popFirst() {
            if namingStartsWord(character, after: words.last, before: rest.first) { words.append(" ") }
            words.append(character)
        }
        return words
    }

    private func namingStartsWord(
        _ character: Swift::Character,
        after previous: Swift::Character?,
        before next: Swift::Character?
    ) -> Swift::Bool {
        guard character.isUppercase, let previous else { return false }
        return previous.isLowercase || (previous.isUppercase && next?.isLowercase == true)
    }

    extension `Naming Compound Type` {
        static func flaggedName(_ declaration: DeclSyntax, words: Naming.Words) -> TokenSyntax? {
            if let node = declaration.as(ClassDeclSyntax.self), Naming.Visitor.extends(node.inheritanceClause) { return nil }
            guard let named = Lint.Scope.Declaration.type(declaration) else { return nil }
            let syntax = Syntax(declaration)
            guard !named.modifiers.contains(where: { $0.name.tokenKind == .keyword(.package) }),
                !Naming.hasFileprivateOrPrivateEffective(syntax, modifiers: named.modifiers),
                named.name.text != "CodingKeys",
                !isLocal(syntax),
                namingWordIsCompound(named.name.text, words: words)
            else { return nil }
            return named.name
        }

        static func isNamespace(_ declaration: DeclSyntax) -> Swift::Bool {
            guard let enumeration = declaration.as(EnumDeclSyntax.self) else { return false }
            return !enumeration.memberBlock.members.contains { $0.decl.is(EnumCaseDeclSyntax.self) }
        }

        private static func isLocal(_ syntax: Syntax) -> Swift::Bool {
            let holder = syntax.ancestorOrSelf { ancestor in
                ancestor.is(MemberBlockSyntax.self) || ancestor.is(CodeBlockSyntax.self) || ancestor.is(ClosureExprSyntax.self)
                    || ancestor.is(AccessorBlockSyntax.self) ? ancestor : nil
            }
            return holder?.is(MemberBlockSyntax.self) == false
        }

        static func isTopLevel(_ syntax: Syntax) -> Swift::Bool {
            syntax.ancestorOrSelf { $0.as(MemberBlockSyntax.self) } == nil
        }
    }
#endif
