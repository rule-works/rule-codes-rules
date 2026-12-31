#if Command
    internal import SwiftSyntax

    internal struct `Testing Checked Build`: Swift.Sendable, Swift.Equatable {
        let platform: Swift::String
        let defaultsOnly: Swift::Bool
        let release: Swift::Bool
    }

    extension `Testing Checked Build` {
        static let all: [Self] = [
            .init(platform: "Linux", defaultsOnly: false, release: false),
            .init(platform: "macOS", defaultsOnly: false, release: false),
            .init(platform: "Linux", defaultsOnly: false, release: true),
            .init(platform: "Linux", defaultsOnly: true, release: false),
            .init(platform: "Windows", defaultsOnly: false, release: false),
        ]

        static let platforms: Swift::Set<Swift::String> = ["Linux", "macOS", "Windows"]

        private static let modules: [Swift::String: Swift::Set<Swift::String>] = [
            "Linux": ["Glibc", "Foundation", "FoundationEssentials", "Dispatch", "XCTest", "Testing"],
            "macOS": ["Darwin", "Foundation", "FoundationEssentials", "Dispatch", "ObjectiveC", "AppKit", "CoreFoundation", "XCTest", "Testing"],
            "Windows": ["WinSDK", "ucrt", "CRT", "Foundation", "FoundationEssentials", "Dispatch", "XCTest", "Testing"],
        ]

        private static let platformModules: Swift::Set<Swift::String> = [
            "Glibc", "Darwin", "ObjectiveC", "AppKit", "WinSDK", "ucrt", "CRT", "UIKit", "WatchKit", "Musl", "Android",
            "Bionic", "WASILibc",
        ]

        func meets(
            _ condition: ExprSyntax,
            declared: Swift::Set<Swift::String>,
            defaults: Swift::Set<Swift::String>
        ) -> Swift::Bool? {
            if let literal = condition.as(BooleanLiteralExprSyntax.self) { return literal.literal.tokenKind == .keyword(.true) }
            if let tuple = condition.as(TupleExprSyntax.self), tuple.elements.count == 1, let only = tuple.elements.first {
                return meets(only.expression, declared: declared, defaults: defaults)
            }
            if let prefix = condition.as(PrefixOperatorExprSyntax.self), prefix.operator.text == "!" {
                return meets(prefix.expression, declared: declared, defaults: defaults).map { !$0 }
            }
            if let sequence = condition.as(SequenceExprSyntax.self) {
                return meets(sequence: Swift::Array(sequence.elements), declared: declared, defaults: defaults)
            }
            if let reference = condition.as(DeclReferenceExprSyntax.self) {
                let name = reference.baseName.text
                if declared.contains(name) {
                    return !defaultsOnly || defaults.contains(name)
                }
                if name == "DEBUG" { return !release }
                return nil
            }
            if let call = condition.as(FunctionCallExprSyntax.self),
                let function = call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text,
                call.arguments.count == 1,
                let argument = call.arguments.first?.expression.trimmedDescription
            {
                switch function {
                case "os":
                    if argument == platform { return true }
                    return argument == "OSX" ? platform == "macOS" : false

                case "canImport":
                    if Self.modules[platform]?.contains(argument) == true { return true }
                    return Self.platformModules.contains(argument) ? false : nil

                case "targetEnvironment":
                    return false

                default:
                    return nil
                }
            }
            return nil
        }

        private func meets(
            sequence elements: [ExprSyntax],
            declared: Swift::Set<Swift::String>,
            defaults: Swift::Set<Swift::String>
        ) -> Swift::Bool? {
            let operators = elements.compactMap { $0.as(BinaryOperatorExprSyntax.self)?.operator.text }
            guard operators.allSatisfy(["&&", "||"].contains) else { return nil }
            let alternatives = elements.split { $0.as(BinaryOperatorExprSyntax.self)?.operator.text == "||" }
            return alternatives.reduce(false) { result, alternative in
                let terms = alternative.filter { !$0.is(BinaryOperatorExprSyntax.self) }
                return Self.or(result, terms.reduce(true) { Self.and($0, meets($1, declared: declared, defaults: defaults)) })
            }
        }

        static func and(_ left: Swift::Bool?, _ right: Swift::Bool?) -> Swift::Bool? {
            if left == false || right == false { return false }
            if left == true, right == true { return true }
            return nil
        }

        static func or(_ left: Swift::Bool?, _ right: Swift::Bool?) -> Swift::Bool? {
            if left == true || right == true { return true }
            if left == false, right == false { return false }
            return nil
        }
    }
#endif
