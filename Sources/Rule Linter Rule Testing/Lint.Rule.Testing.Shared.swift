#if Command
    internal import SwiftSyntax

    internal func testingAttribute(_ attributes: AttributeListSyntax, named names: Swift::String...) -> AttributeSyntax? {
        attributes.compactMap { $0.as(AttributeSyntax.self) }.first { attribute in
            let written = "." + attribute.attributeName.trimmedDescription
            return names.contains { written.hasSuffix("." + $0) }
        }
    }

    internal func testingHasAttribute(_ attributes: AttributeListSyntax, named name: Swift::String) -> Swift::Bool {
        testingAttribute(attributes, named: name) != nil
    }

    internal func testingPrefixes(_ names: [Swift::String]) -> [[Swift::String]] {
        names.reduce(into: []) { prefixes, name in prefixes.append((prefixes.last ?? []) + [name]) }
    }
#endif
