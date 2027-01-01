#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum `Product Markup Visitor` {
    }

    extension `Product Markup Visitor` {
        static func found(in tree: some SyntaxProtocol) -> [(position: AbsolutePosition, text: Swift::String)] {
            var found: [(position: AbsolutePosition, text: Swift::String)] = []
            Lint.Syntax.walk(in: tree) { node in
                if let node = node.as(FunctionCallExprSyntax.self) {
                    let callee = node.calledExpression.trimmedDescription
                    if callee == "HTML.Raw" || callee.hasSuffix(".HTML.Raw") {
                        found.append((node.positionAfterSkippingLeadingTrivia, "`HTML.Raw`"))
                        return .skipChildren
                    }
                    if node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "attribute",
                        node.arguments.count == 2,
                        node.arguments.first.map({ text($0.expression) == "class" }) == true,
                        let value = node.arguments.last, value.expression.is(StringLiteralExprSyntax.self)
                    {
                        found.append((value.positionAfterSkippingLeadingTrivia, "a class name as a literal string"))
                        return .skipChildren
                    }
                    return .visitChildren
                }
                if let node = node.as(SequenceExprSyntax.self) {
                    let elements = Swift::Array(node.elements)
                    guard elements.count >= 3,
                        elements.enumerated().allSatisfy({ index, element in
                            index % 2 == 0
                                ? element.is(StringLiteralExprSyntax.self)
                                : element.as(BinaryOperatorExprSyntax.self)?.operator.text == "+"
                        })
                    else { return .visitChildren }
                    let text = elements.compactMap { $0.as(StringLiteralExprSyntax.self).map(plain) }.joined()
                    found += judge(text, at: node.positionAfterSkippingLeadingTrivia)
                    return .skipChildren
                }
                if let node = node.as(StringLiteralExprSyntax.self) {
                    if !searched(node) { found += judge(plain(node), at: node.positionAfterSkippingLeadingTrivia) }
                    return .skipChildren
                }
                return .visitChildren
            }
            return found
        }

        private static func searched(_ node: StringLiteralExprSyntax) -> Swift::Bool {
            guard let argument = node.parent?.as(LabeledExprSyntax.self),
                let arguments = argument.parent?.as(LabeledExprListSyntax.self), arguments.first?.id == argument.id,
                let call = arguments.parent?.as(FunctionCallExprSyntax.self),
                let member = call.calledExpression.as(MemberAccessExprSyntax.self)
            else { return false }
            return Self.searching.contains(member.declName.baseName.text)
        }

        private static let searching: Swift::Set<Swift::String> = [
            "contains", "firstRange", "hasPrefix", "hasSuffix", "range", "ranges", "replacing", "split",
        ]

        private static func judge(
            _ text: Swift::String,
            at position: AbsolutePosition
        ) -> [(position: AbsolutePosition, text: Swift::String)] {
            if markup(text) { return [(position, "markup in a string literal")] }
            if css(text) { return [(position, "CSS in a string literal")] }
            return []
        }

        static func plain(_ node: StringLiteralExprSyntax) -> Swift::String {
            var text = ""
            for segment in node.segments {
                if let plain = segment.as(StringSegmentSyntax.self) { text += plain.content.text } else { text += " " }
            }
            return text
        }

        static func text(_ expression: ExprSyntax) -> Swift::String? {
            expression.as(StringLiteralExprSyntax.self).map(plain)
        }

        static func markup(_ text: Swift::String) -> Swift::Bool {
            var rest = text[...]
            while let open = rest.firstIndex(of: "<") {
                rest = rest[open...].dropFirst()
                let closing = rest.first == "/"
                let tag = closing ? rest.dropFirst() : rest
                let name = tag.prefix { $0.isLowercase || $0.isNumber }
                guard Self.elements.contains(Swift::String(name)) else { continue }
                let after = tag.dropFirst(name.count)
                switch after.first {
                case "/": return true
                case ">": if closing || text.contains("</\(name)>") { return true }

                case " ":
                    let attributes = after.prefix { $0 != ">" && $0 != "<" }
                    if attributes.contains("="), after.dropFirst(attributes.count).first == ">" { return true }

                default: continue
                }
            }
            return false
        }

        static let elements: Swift::Set<Swift::String> = [
            "a", "abbr", "address", "area", "article", "aside", "audio", "b", "base", "bdi", "bdo", "blockquote", "body",
            "br", "button", "canvas", "caption", "cite", "code", "col", "colgroup", "data", "datalist", "dd", "del",
            "details", "dfn", "dialog", "div", "dl", "dt", "em", "embed", "fieldset", "figcaption", "figure", "footer",
            "form", "h1", "h2", "h3", "h4", "h5", "h6", "head", "header", "hgroup", "hr", "html", "i", "iframe", "img",
            "input", "ins", "kbd", "label", "legend", "li", "link", "main", "map", "mark", "menu", "meta", "meter", "nav",
            "noscript", "object", "ol", "optgroup", "option", "output", "p", "picture", "pre", "progress", "q", "rp",
            "rt", "ruby", "s", "samp", "script", "search", "section", "select", "slot", "small", "source", "span",
            "strong", "style", "sub", "summary", "sup", "table", "tbody", "td", "template", "textarea", "tfoot", "th",
            "thead", "time", "title", "tr", "track", "u", "ul", "var", "video", "wbr",
            "svg", "circle", "clippath", "defs", "ellipse", "g", "image", "line", "lineargradient", "marker", "mask",
            "path", "pattern", "polygon", "polyline", "radialgradient", "rect", "stop", "symbol", "text", "textpath",
            "tspan", "use",
        ]

        static func css(_ text: Swift::String) -> Swift::Bool {
            if text.contains("@media") { return true }
            var before: Swift::Character?
            var rest = text[...]
            while let character = rest.popFirst() {
                if character == "{", let before, before.isLetter || before.isNumber || ")]*".contains(before) {
                    let property = rest.drop { $0.isWhitespace }
                    let after = property.drop { $0.isLowercase || $0 == "-" }
                    if after.count < property.count, after.drop(while: { $0 == " " }).first == ":" { return true }
                }
                if character != " " { before = character }
            }
            return false
        }
    }
#endif
