#if Command
    internal import Lint
    internal import Package
    internal import Fleet
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    internal func architectureClaims(
        _ declaration: Manifest.Facts.Declaration,
        repository: Fleet.Repository.Coordinate,
        extendsStandard: Swift::Bool = false
    ) -> Swift::Bool {
        let name = Package.Name(_unchecked: repository.name)
        if Manifest.concepts(of: name).contains(Package.Concept(type: declaration.path)) { return true }
        if extendsStandard, repository.kind == .composition,
            architecturePrefixes(of: declaration.path.dropLast()).contains(where: { Package.Concept(type: $0) == Manifest.concept(of: name) })
        {
            return true
        }
        if architectureCompositionNamespace(Swift::Array(declaration.path.dropLast()), repository: repository) {
            return true
        }
        let words = architectureClaimWords(of: name)
        guard words.count >= 2, declaration.path.count >= 2, let root = declaration.path.first,
            words[0] == Package.Concept(type: [root]).text + "er"
        else { return false }
        let rest = words.dropFirst().joined()
        return architecturePrefixes(of: declaration.path.dropFirst()).contains { Package.Concept(type: $0).text == rest }
    }

    internal func architectureImportsItsStandard(
        _ modules: some Swift::Sequence<Swift::String>,
        repository: Fleet.Repository.Coordinate
    ) -> Swift::Bool {
        let concept = Manifest.concept(of: Package.Name(_unchecked: repository.name)).text
        let key = Package::Package.Module(of: concept).name.filter { $0.isLetter || $0.isNumber }
        return modules.contains { module in
            let text = Swift::String(module.lowercased().filter { $0.isLetter || $0.isNumber })
            return text.count > key.count && text.hasPrefix(key)
        }
    }

    internal func architectureClaimWords(of name: Package.Name) -> [Swift::String] {
        if let vendor = ManifestVendor(name) { return vendor.claim }
        let publisher = Fleet.Repository.Name.namespace(name.underlying) ?? Fleet.Repository.Name.vendor(name.underlying)
        return architecturePackageWords(of: publisher.map { Package.Name(_unchecked: $0) } ?? name)
    }

    internal func architecturePackageWords(of name: Package.Name) -> [Swift::String] {
        let words = name.underlying.split(separator: "-").map { Package.Concept(type: [$0]).text }
        return words.joined() == Package.Concept(name).text ? words : Swift::Array(words.dropFirst())
    }

    internal func architectureCompositionNamespace(
        _ path: [Swift::String],
        repository: Fleet::Fleet.Repository.Coordinate
    ) -> Swift::Bool {
        guard repository.kind == .composition else { return false }
        let packageKey = Package.Concept(Package.Name(_unchecked: repository.name)).text
        var rest = path.dropFirst()
        while !rest.isEmpty {
            if architecturePrefixes(of: rest).contains(where: { Package.Concept(type: $0).text == packageKey }) { return true }
            rest = rest.dropFirst()
        }
        return false
    }

    internal func architecturePrefixes(of path: Swift::ArraySlice<Swift::String>) -> [Swift::ArraySlice<Swift::String>] {
        var prefixes: [Swift::ArraySlice<Swift::String>] = []
        var rest = path
        while !rest.isEmpty {
            prefixes.append(rest)
            rest = rest.dropLast()
        }
        return prefixes
    }
#endif
