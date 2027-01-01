#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftParser
    internal import SwiftSyntax

    internal final class `Naming Macro Expansion Short Name Finder` {
        var matches: [(literal: StringLiteralExprSyntax, name: Swift::String)] = []

        init(viewMode _: SyntaxTreeViewMode) {}
    }

    private func namingMacroExpansionShortNameIsMessage(_ node: StringLiteralExprSyntax) -> Swift::Bool {
        let found = node.ancestorOrSelf { ancestor -> Syntax? in
            if let argument = ancestor.as(LabeledExprSyntax.self) { return argument.label?.text == "message" ? ancestor : nil }
            guard let call = ancestor.as(FunctionCallExprSyntax.self) else {
                return ancestor.is(ThrowStmtSyntax.self) || ancestor.is(CodeBlockItemSyntax.self) ? ancestor : nil
            }
            let callee =
                call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName
                ?? call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName
            return ["Message", "Diagnostic", "Error"].contains { callee?.text.hasSuffix($0) == true } ? ancestor : nil
        }
        return found?.is(CodeBlockItemSyntax.self) == false
    }

    private func namingMacroExpansionShortNameGeneratedSource(
        _ node: StringLiteralExprSyntax
    ) -> Swift::String {
        var source = ""
        for segment in node.segments {
            switch segment {
            case .stringSegment(let text):
                source += namingMacroExpansionShortNameUnescaped(
                    text.content.text,
                    delimiter: node.openingPounds?.text ?? ""
                )

            case .expressionSegment:
                if !source.hasSuffix("__macro_interpolation__") { source += "__macro_interpolation__" }
            }
        }
        return source
    }

    private func namingMacroExpansionShortNameUnescaped(
        _ text: Swift::String,
        delimiter: Swift::String
    ) -> Swift::String {
        let escape = "\\" + delimiter
        var parts = Swift::ArraySlice(text.split(separator: escape, omittingEmptySubsequences: false))
        var result = parts.prefix(1).joined()
        parts = parts.dropFirst()
        while var part = parts.popFirst() {
            switch part.popFirst() {
            case nil:
                part = "\\" + delimiter + parts.prefix(1).joined()
                parts = parts.dropFirst()

            case "\\": result += "\\"
            case "n": result += "\n"
            case "t": result += "\t"
            case "r": result += "\r"
            case "0": result += "\0"
            case "\"": result += "\""
            case "'": result += "'"

            case "u":
                let digits = part.dropFirst().prefix { $0 != "}" }
                let after = part.dropFirst().dropFirst(digits.count)
                if part.first == "{", after.first == "}", let value = Swift::UInt32(digits, radix: 16),
                    let scalar = Swift::Unicode.Scalar(value)
                {
                    result.unicodeScalars.append(scalar)
                    part = after.dropFirst()
                } else {
                    result += escape + "u"
                }

            default: result += " "
            }
            result += part
        }
        return result
    }

    private func namingMacroExpansionShortNameAliases(in source: Swift::String) -> [Swift::String] {
        source.split(separator: "typealias", omittingEmptySubsequences: false).dropFirst().compactMap { rest in
            let spaced = rest.drop(while: \.isWhitespace)
            let name = spaced.prefix { $0.isLetter || $0.isNumber || $0 == "_" }
            let isAlias = rest.first?.isWhitespace == true && spaced.dropFirst(name.count).first { !$0.isWhitespace } == "="
            return isAlias ? Swift::String(name) : nil
        }
    }

    extension `Naming Macro Expansion Short Name Finder` {

        func walk(_ root: some SyntaxProtocol) {
            var generated: [(literal: StringLiteralExprSyntax, source: Swift::String)] = []
            Lint.Syntax.walk(in: root) { node in
                if node.is(FunctionDeclSyntax.self) { return .skipChildren }
                guard let literal = node.as(StringLiteralExprSyntax.self) else { return .visitChildren }
                if namingMacroExpansionShortNameIsMessage(literal) { return .skipChildren }
                generated.append((literal, namingMacroExpansionShortNameGeneratedSource(literal)))
                return .skipChildren
            }
            let declared = Swift::Set(generated.flatMap { namingMacroExpansionShortNameAliases(in: $0.source) })
            for (literal, source) in generated {
                var reported = declared
                for name in `Naming Macro Expansion Short Name Type Finder`.names(in: Parser.parse(source: source))
                where reported.insert(name).inserted {
                    matches.append((literal: literal, name: name))
                }
            }
        }
    }
#endif
