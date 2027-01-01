#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `unification typealias` = Lint.Rule(
            .`unification typealias`,
            repair: { source in namingUnificationTypealiasRepair(source) },
            sites: { source in
                `Naming Unification Typealias Visitor`(index: source.index).sites(in: source.tree)
            }
        )
    }

    internal struct `Naming Unification Typealias Visitor` {
        let index: Lint.Source.Index
    }

    extension `Naming Unification Typealias Visitor` {

        private func enclosingTypeName(of node: TypeAliasDeclSyntax) -> Swift::String? {
            node.ancestorOrSelf { ancestor in
                Lint.Scope.Declaration.implementation(ancestor).map { Lint.Scope.Declaration.written($0) }
            }
        }

        private func conformsToProtocolDeclaredElsewhere(_ type: Swift::String) -> Swift::Bool {
            index.protocols(reachableFrom: type).contains { name in
                index.associatedTypes[name] == nil && !Self.standardWithoutAssociatedTypes.contains(name)
            }
        }

        private static let standardWithoutAssociatedTypes: Swift::Set<Swift::String> = [
            "Sendable", "SendableMetatype", "Equatable", "Hashable", "Comparable", "Codable", "Encodable", "Decodable",
            "Error", "CustomStringConvertible", "CustomDebugStringConvertible", "AnyObject", "Copyable", "Escapable",
            "BitwiseCopyable",
        ]

        private static func holder(of node: TypeAliasDeclSyntax) -> Syntax? {
            node.ancestorOrSelf { ancestor in
                ancestor.is(MemberBlockSyntax.self) || ancestor.is(CodeBlockSyntax.self) || ancestor.is(ClosureExprSyntax.self) ? ancestor : nil
            }
        }

        private static let elementNames: Set<Swift::String> = [
            "a",
            "animate",
            "animateMotion",
            "animateTransform",
            "circle",
            "clipPath",
            "defs",
            "desc",
            "discard",
            "ellipse",
            "feBlend",
            "feColorMatrix",
            "feComponentTransfer",
            "feComposite",
            "feConvolveMatrix",
            "feDiffuseLighting",
            "feDisplacementMap",
            "feDistantLight",
            "feDropShadow",
            "feFlood",
            "feFuncA",
            "feFuncB",
            "feFuncG",
            "feFuncR",
            "feGaussianBlur",
            "feImage",
            "feMerge",
            "feMergeNode",
            "feMorphology",
            "feOffset",
            "fePointLight",
            "feSpecularLighting",
            "feSpotLight",
            "feTile",
            "feTurbulence",
            "filter",
            "foreignObject",
            "g",
            "image",
            "line",
            "linearGradient",
            "marker",
            "mask",
            "metadata",
            "mpath",
            "path",
            "pattern",
            "polygon",
            "polyline",
            "radialGradient",
            "rect",
            "script",
            "set",
            "stop",
            "style",
            "svg",
            "switch",
            "symbol",
            "text",
            "textPath",
            "title",
            "tspan",
            "use",
            "view",
        ]

        private static let markupTagNames: Set<Swift::String> = [
            "a",
            "abbr",
            "address",
            "area",
            "article",
            "aside",
            "audio",
            "b",
            "base",
            "bdi",
            "bdo",
            "big",
            "blockquote",
            "body",
            "br",
            "button",
            "canvas",
            "caption",
            "center",
            "cite",
            "code",
            "col",
            "colgroup",
            "data",
            "datalist",
            "dd",
            "del",
            "details",
            "dfn",
            "dialog",
            "dir",
            "div",
            "dl",
            "dt",
            "em",
            "embed",
            "fieldset",
            "figcaption",
            "figure",
            "font",
            "footer",
            "form",
            "frame",
            "frameset",
            "h1",
            "h2",
            "h3",
            "h4",
            "h5",
            "h6",
            "head",
            "header",
            "hgroup",
            "hr",
            "html",
            "i",
            "iframe",
            "img",
            "input",
            "ins",
            "kbd",
            "label",
            "legend",
            "li",
            "link",
            "main",
            "map",
            "mark",
            "marquee",
            "menu",
            "meta",
            "meter",
            "nav",
            "nobr",
            "noembed",
            "noframes",
            "noscript",
            "object",
            "ol",
            "optgroup",
            "option",
            "output",
            "p",
            "param",
            "picture",
            "plaintext",
            "pre",
            "progress",
            "q",
            "rb",
            "rp",
            "rt",
            "rtc",
            "ruby",
            "s",
            "samp",
            "script",
            "search",
            "section",
            "select",
            "slot",
            "small",
            "source",
            "span",
            "strike",
            "strong",
            "style",
            "sub",
            "summary",
            "sup",
            "table",
            "tbody",
            "td",
            "template",
            "textarea",
            "tfoot",
            "th",
            "thead",
            "time",
            "title",
            "tr",
            "track",
            "tt",
            "u",
            "ul",
            "var",
            "video",
            "wbr",
        ]

        private static let bridgedModules: Swift::Set<Swift::String> = [
            "Swift", "Synchronization", "Dispatch", "Foundation",
        ]

        private static func isElement(_ name: Swift::String, of owner: Swift::String) -> Swift::Bool {
            switch owner.split(separator: ".").last {
            case "SVG": elementNames.contains(name)
            case "HTML": markupTagNames.contains(name)
            default: false
            }
        }

        func reports(_ node: TypeAliasDeclSyntax) -> Swift::Bool {
            guard let member = node.initializer.value.as(MemberTypeSyntax.self), member.genericArgumentClause == nil,
                !node.modifiers.contains(where: { [.keyword(.private), .keyword(.fileprivate)].contains($0.name.tokenKind) })
            else { return false }
            let name = Lint.Syntax.Identifier.unescaped(node.name.text)
            let leaf = Lint.Syntax.Identifier.unescaped(member.name.text)
            guard leaf.lowercased() != name.lowercased(), !Naming.isProtocolSentinel(member.name.text),
                member.baseType.as(IdentifierTypeSyntax.self).map({ Self.bridgedModules.contains($0.name.text) }) != true
            else { return false }
            guard let holder = Self.holder(of: node) else {
                return !leaf.allSatisfy(\.isNumber) && !Self.elementNames.contains(name)
            }
            guard holder.is(MemberBlockSyntax.self), !Naming.isInsideConformingContext(Syntax(node)) else { return false }
            guard let owner = enclosingTypeName(of: node) else { return true }
            return !index.witnesses(associatedType: node.name.text, on: owner) && !conformsToProtocolDeclaredElsewhere(owner)
                && !Self.isElement(name, of: owner)
        }

        static func isInternalFileScope(_ node: TypeAliasDeclSyntax) -> Swift::Bool {
            holder(of: node) == nil
                && !node.modifiers.contains(where: {
                    [.keyword(.public), .keyword(.package), .keyword(.open)].contains($0.name.tokenKind)
                })
        }

        func sites(in tree: SourceFileSyntax) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(TypeAliasDeclSyntax.self, in: tree, where: reports).map { Lint.Rule.Site($0.typealiasKeyword) }
        }
    }
#endif
