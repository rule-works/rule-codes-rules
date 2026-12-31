#if Command
    internal import Path
    internal import Byte
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `diagnostic message format` = Lint.Rule(.`diagnostic message format`) { source in
            guard namingDiagnosticFormatIsLintRuleSource(source.address) else {
                return []
            }
            return Lint.Syntax.collect(PatternBindingSyntax.self, in: source.tree, where: namingDiagnosticFormatIsMalformed)
                .map { Lint.Rule.Site($0.pattern) }
        }
    }

    internal func namingDiagnosticFormatIsLintRuleSource(_ file: Path::Path) -> Swift::Bool {
        let filePath = file.portable
        let components = filePath.split(separator: "/", omittingEmptySubsequences: true)
        guard let filename = components.last, filename.hasPrefix("Lint.Rule."), filename.hasSuffix(".swift"),
            components.dropLast().contains("Sources"), !components.contains(where: { $0.hasPrefix(".") })
        else { return false }
        return filename.filter { $0 == "." }.count >= 4
    }

    internal func namingDiagnosticFormatMatches(_ text: Swift::String) -> Swift::Bool {
        var bytes = Swift::ArraySlice([Byte](utf8: text))
        guard bytes.first?.bitPattern == 0x5B else { return false }
        bytes = bytes.dropFirst()
        guard let first = bytes.first,
            (first.bitPattern >= 0x61 && first.bitPattern <= 0x7A) || first.bitPattern == 0x5F
        else { return false }
        bytes = bytes.dropFirst()
        while let byte = bytes.first, namingDiagnosticFormatIsWord(byte) || byte.bitPattern == 0x2D {
            bytes = bytes.dropFirst()
        }
        guard bytes.first?.bitPattern == 0x5D else { return false }
        bytes = bytes.dropFirst()
        guard let space = bytes.first, namingDiagnosticFormatIsWhitespace(space)
        else { return false }
        while let byte = bytes.first, namingDiagnosticFormatIsWhitespace(byte) {
            bytes = bytes.dropFirst()
        }
        guard let citationFirst = bytes.first, citationFirst.bitPattern != 0x3A else { return false }
        bytes = bytes.dropFirst()
        while let byte = bytes.first, byte.bitPattern != 0x3A {
            bytes = bytes.dropFirst()
        }
        guard bytes.first?.bitPattern == 0x3A else { return false }
        bytes = bytes.dropFirst()
        return bytes.first.map(namingDiagnosticFormatIsWhitespace) == true
    }

    private func namingDiagnosticFormatIsWord(_ byte: Byte) -> Swift::Bool {
        (byte.bitPattern >= 0x61 && byte.bitPattern <= 0x7A) || (byte.bitPattern >= 0x41 && byte.bitPattern <= 0x5A)
            || (byte.bitPattern >= 0x30 && byte.bitPattern <= 0x39) || byte.bitPattern == 0x5F
    }

    private func namingDiagnosticFormatIsWhitespace(_ byte: Byte) -> Swift::Bool {
        byte.bitPattern == 0x20 || byte.bitPattern == 0x09 || byte.bitPattern == 0x0A || byte.bitPattern == 0x0D
            || byte.bitPattern == 0x0B || byte.bitPattern == 0x0C
    }

    private func namingDiagnosticFormatIsMalformed(_ binding: PatternBindingSyntax) -> Swift::Bool {
        guard let node = binding.parent?.parent?.as(VariableDeclSyntax.self),
            node.bindingSpecifier.tokenKind == .keyword(.let),
            node.modifiers.contains(where: { $0.name.tokenKind == .keyword(.static) }),
            let pattern = binding.pattern.as(IdentifierPatternSyntax.self),
            pattern.identifier.text == "message",
            let initializer = binding.initializer,
            let concatenated = namingDiagnosticFormatConcatenatedLiteral(initializer.value)
        else { return false }
        return !namingDiagnosticFormatMatches(concatenated)
    }

    internal func namingDiagnosticFormatConcatenatedLiteral(
        _ expression: ExprSyntax
    ) -> Swift::String? {
        if let literal = expression.as(StringLiteralExprSyntax.self) {
            return namingDiagnosticFormatLiteralText(literal)
        }
        guard let sequence = expression.as(SequenceExprSyntax.self) else { return nil }
        let parts = sequence.elements.prefix { element in
            element.is(StringLiteralExprSyntax.self) || element.as(BinaryOperatorExprSyntax.self)?.operator.text == "+"
        }
        .compactMap { $0.as(StringLiteralExprSyntax.self).map(namingDiagnosticFormatLiteralText) }
        return parts.isEmpty ? nil : parts.joined()
    }

    private func namingDiagnosticFormatLiteralText(
        _ literal: StringLiteralExprSyntax
    ) -> Swift::String {
        var text = ""
        for segment in literal.segments {
            switch segment {
            case .stringSegment(let stringSegment):
                text += namingDiagnosticFormatUnescaped(stringSegment.content.text)

            case .expressionSegment(let expressionSegment):
                text += expressionSegment.trimmedDescription
            }
        }
        return text
    }

    private func namingDiagnosticFormatUnescaped(_ text: Swift::String) -> Swift::String {
        var unescaped = ""
        var rest = Swift::Substring(text)
        while let character = rest.popFirst() {
            guard character == "\\", let escaped = rest.popFirst() else {
                unescaped.append(character)
                continue
            }
            switch escaped {
            case "n": unescaped.append("\n")
            case "t": unescaped.append("\t")
            case "\"", "\\": unescaped.append(escaped)
            default: unescaped += "\\\(escaped)"
            }
        }
        return unescaped
    }
#endif
