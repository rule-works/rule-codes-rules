#if Command
    internal import Path
    internal import File_System
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import Rule_Linter_Rule_Seam
    internal import Rule_Linter_Rule_Adapter
    internal import SwiftSyntax

    extension Lint.Rule {
        internal static func productSites(
            _ source: borrowing Lint.Source.Parsed,
            sites: (ProductPlace) -> [Lint.Rule.Site]?
        ) -> [Lint.Rule.Site]? {
            guard !Lint.Rule.Scope.File.isManifest(source.path), let place = ProductPlace(source) else { return nil }
            return sites(place)
        }

        internal static func productObservation(
            _ source: borrowing Lint.Source.Parsed,
            severity: Diagnostic.Severity,
            identifier: Swift::String,
            findings: (ProductPlace) -> [(position: AbsolutePosition, message: Swift::String)]?
        ) -> Lint.Rule.Observation {
            guard !Lint.Rule.Scope.File.isManifest(source.path), let place = ProductPlace(source), let found = findings(place)
            else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            return Lint.Rule.Observation(
                findings: found.map { finding in
                    return source.record(
                        at: finding.position,
                        severity: severity,
                        identifier: identifier,
                        message: finding.message
                    )
                },
                coverage: .measured
            )
        }
    }

    extension Lint.Rule {
        public static let `ambient input` = Lint.Rule(
            .`ambient input`,
            observe: { source, severity in
                if let test = Lint.Rule.ambientInputs(ofTest: source) { return test }
                return Lint.Rule.productObservation(source, severity: severity, identifier: "ambient input") { place in
                    guard place.shippedRoot else { return nil }
                    return Product.Ambient.Visitor.found(in: source.tree).map { found in
                        (
                            found.position,
                            Lint.Definition.`ambient input`.rule.message(
                                here: "`\(found.text)` in `\(place.target)` makes its own; take it as a parameter, or as a "
                                    + "closure handed in at composition."
                            )
                        )
                    }
                }
            }
        )
    }

    extension Lint.Rule {
        public static let `client contract` = Lint.Rule(.`client contract`) { source in
            `Product Client Contract Visitor`.findings(in: source.tree)
        }
    }

    internal let productPrincipalNames: Swift::Set<Swift::String> = ["principal", "maker", "session", "asker"]

    internal func productNamesPrincipal(_ type: Swift::String) -> Swift::Bool {
        let components = type.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "_" }).map(Swift::String.init)
        let principals: Swift::Set<Swift::String> = ["Principal", "User", "Maker", "Session"]
        return components.first.map(principals.contains) == true
    }

    internal func productCoderless(_ type: TypeSyntax) -> Swift::String? {
        `Product Coderless Walker`.reason(in: type)
    }

    extension Lint.Rule {
        public static let `core import` = Lint.Rule(.`core import`) { source in
            Lint.Rule.productSites(source) { place in
                guard place.core else { return nil }
                return source.tree.statements.flatMap { productImports($0.item) }.compactMap { node -> Lint.Rule.Site? in
                    let module = node.path.map(\.name.text).joined(separator: ".")
                    guard let kind = productCoreForbidden(module) else { return nil }
                    if kind == "Foundation", place.role == "Words" {
                        return Lint.Rule.Site(node, case: "Foundation in Words", ["target": place.target, "module": module])
                    }
                    return Lint.Rule.Site(node, case: "import", ["target": place.target, "module": module, "kind": kind])
                }
            }
        }
    }

    internal func productCoreForbidden(_ dotted: Swift::String) -> Swift::String? {
        let module = Swift::String(dotted.prefix { $0 != "." })
        if module.hasPrefix("Foundation") || module == "CoreFoundation" { return "Foundation" }
        if ["Darwin", "Glibc", "Musl", "WinSDK", "Android", "ucrt", "CRT", "WASILibc"].contains(module) {
            return "the C library"
        }
        if ["Dispatch", "os", "OSLog", "Combine"].contains(module) || productPlatformModules.contains(module) {
            return "a system framework"
        }
        if module.hasPrefix("File_System") || module.hasPrefix("Thread") || module.hasPrefix("Kernel")
            || module.hasPrefix("Process")
        {
            return "a file system, thread or process package"
        }
        if ["SQLite", "PostgreSQL", "GRDB", "PostgresNIO", "MySQLNIO"].contains(module) { return "a database driver" }
        if module.hasPrefix("NIO") || module.hasPrefix("Hummingbird") || module.hasPrefix("HTTP_Server")
            || module == "AsyncHTTPClient" || module == "Vapor"
        {
            return "a server"
        }
        if module == "Dependencies" || module == "DependenciesMacros" || module == "ComposableArchitecture" {
            return "a dependencies library"
        }
        return nil
    }

    internal let productPlatformModules: Swift::Set<Swift::String> = [
        "AppKit", "UIKit", "SwiftUI", "Cocoa", "WatchKit", "AVFoundation", "AVFAudio", "AVKit", "ScreenCaptureKit",
        "WebKit", "CloudKit", "Metal", "MetalKit", "Vision", "VisionKit", "Speech", "PhotosUI", "Photos", "PDFKit",
        "QuickLook", "StoreKit", "MapKit", "CoreLocation", "CoreMedia", "CoreVideo", "CoreImage", "CoreText", "QuartzCore",
        "Quartz", "ImageIO", "CoreGraphics", "Security", "CryptoKit", "Network", "UniformTypeIdentifiers", "Accelerate",
        "SystemConfiguration", "CoreServices", "UserNotifications", "AppIntents", "WidgetKit", "CoreData", "SwiftData",
        "CoreSpotlight", "CoreML", "NaturalLanguage", "FoundationModels", "Contacts", "EventKit",
    ]

    internal func productImports(_ item: CodeBlockItemSyntax.Item) -> [ImportDeclSyntax] {
        if let node = item.as(ImportDeclSyntax.self) { return [node] }
        guard let conditional = item.as(IfConfigDeclSyntax.self) else { return [] }
        return conditional.clauses.compactMap { $0.elements?.as(CodeBlockItemListSyntax.self) }
            .flatMap { list in list.flatMap { productImports($0.item) } }
    }

    extension Lint.Rule {
        public static let `heavy dependency` = Lint.Rule(
            .`heavy dependency`,
            observe: { source, severity in
                let nested = !Manifest.isRoot(source)
                let traits = `Product Heavy Trait Visitor`.found(in: source.tree)
                return Lint.Rule.observation(manifest: source, severity: severity, identifier: "heavy dependency") { graph in
                    guard !productManifestIsLeaf(nested: nested, graph) else { return nil }
                    return productHeavyDependencyFindings(graph) + productHeavyTraitFindings(traits, graph)
                }
            }
        )
    }

    internal func productHeavyTraitFindings(
        _ traits: [(position: AbsolutePosition, trait: Swift::String, package: Swift::String)],
        _ graph: Package.Manifest.Declaration
    ) -> [(position: AbsolutePosition, message: Swift::String)] {
        let shipped = Swift::Set(
            graph.targets.filter { $0.kind != .test }.flatMap { target in
                target.edges.compactMap { edge -> Swift::String? in
                    guard case .product(_, let package) = edge.reference else { return nil }
                    return package.lowercased()
                }
            }
        )
        return traits.filter { shipped.contains($0.package) }.map { found in
            (
                found.position,
                Lint.Definition.`heavy dependency`.rule.message(
                    case: "trait",
                    ["package": found.package, "trait": found.trait]
                )
            )
        }
    }

    internal func productHeavyDependencyFindings(
        _ graph: Package.Manifest.Declaration
    ) -> [(position: AbsolutePosition, message: Swift::String)] {
        let definition = Lint.Definition.`heavy dependency`
        var findings: [(position: AbsolutePosition, message: Swift::String)] = []
        for target in graph.targets where target.kind != .test {
            if !productIsTestSupport(target.name) {
                for edge in target.edges {
                    let support: Swift::String? =
                        switch edge.reference {
                        case .target(let name): productIsTestSupport(name) ? "`\(name)`" : nil
                        case .product(let name, let package): productIsTestSupport(name) ? "`\(name)` of `\(package)`" : nil
                        }
                    guard let support else { continue }
                    let values = ["target": target.name, "support": support]
                    findings.append((edge.position, definition.rule.message(case: "linked Test Support", values)))
                }
            }
            if target.kind == .system {
                findings.append((target.position, definition.rule.message(case: "system library", ["target": target.name])))
            }
            for edge in target.edges {
                guard case .product(let name, let package) = edge.reference, productIsHeavy(name, of: package) else {
                    continue
                }
                let values = ["target": target.name, "product": name, "package": package]
                findings.append((edge.position, definition.rule.message(case: "heavy product", values)))
            }
        }
        return findings
    }

    extension Lint.Rule {
        public static let `product isolation` = Lint.Rule(
            .`product isolation`,
            observe: { source, severity in
                let settings = Product.Settings.Visitor(in: source.tree)
                let nested = !Manifest.isRoot(source)
                return Lint.Rule.observation(manifest: source, severity: severity, identifier: "product isolation") {
                    productIsolationFindings($0, settings: settings, leaf: productManifestIsLeaf(nested: nested, $0))
                }
            }
        )
    }

    internal func productIsolationFindings(
        _ graph: Package.Manifest.Declaration,
        settings: Product.Settings.Visitor,
        leaf: Swift::Bool
    ) -> [(position: AbsolutePosition, message: Swift::String)] {
        let definition = Lint.Definition.`product isolation`
        var findings: [(position: AbsolutePosition, message: Swift::String)] = []
        if !settings.languageModeSix, let position = graph.position {
            findings.append((position, definition.rule.message(here: "The package does not state `swiftLanguageModes: [.v6]`.")))
        }
        for target in graph.targets where [.regular, .executable, .test].contains(target.kind) {
            let own = settings.targets[target.name] ?? Product.Settings()
            let interface = leaf && productIsInterfaceTarget(target.name)
            if own.mainActor || settings.global.mainActor, !interface {
                findings.append(
                    (
                        target.position,
                        definition.rule.message(
                            here: "`\(target.name)` is not an app leaf's UI target and is under default MainActor "
                                + "isolation, which pins every client of it to the main actor."
                        )
                    )
                )
            }
            let features = own.features.union(settings.global.features)
            let missing = ["NonisolatedNonsendingByDefault", "InferIsolatedConformances"].filter { !features.contains($0) }
            if !missing.isEmpty {
                findings.append(
                    (
                        target.position,
                        definition.rule.message(
                            here: "`\(target.name)` does not enable " + missing.map { "`\($0)`" }.joined(separator: " or ") + "."
                        )
                    )
                )
            }
        }
        return findings
    }

    internal func productIsInterfaceTarget(_ name: Swift::String) -> Swift::Bool {
        var words = name.split(separator: " ").map(Swift::String.init)
        if words.last == "Tests" { _ = words.popLast() }
        return words.last.map(ProductPlace.interfaceRoles.contains) == true
    }

    extension Lint.Rule {
        public static let `layer import` = Lint.Rule(
            .`layer import`,
            observe: { source, severity in
                guard Lint.Seam.Manifest.prefix(of: source.path) != nil else {
                    return Lint.Framework.layers(source, severity)
                }
                let layers = Lint.Seam.Manifest.observation(
                    of: source,
                    severity: severity,
                    identifier: "layer import",
                    findings: Lint.Seam.Manifest.layers
                )
                let nested = !Manifest.isRoot(source)
                let tests = Lint.Rule.observation(manifest: source, severity: severity, identifier: "layer import") { graph in
                    guard !productManifestIsLeaf(nested: nested, graph) else { return nil }
                    return graph.targets.filter { $0.kind == .test }.flatMap { target in
                        target.edges.compactMap { edge -> (position: AbsolutePosition, message: Swift::String)? in
                            let name: Swift::String
                            switch edge.reference {
                            case .target(let target): name = target
                            case .product(let product, _): name = product
                            }
                            guard let last = name.split(separator: " ").last.map(Swift::String.init),
                                productLeafAdapters.contains(last)
                            else { return nil }
                            return (
                                edge.position,
                                Lint.Definition.`layer import`.rule.message(
                                    case: "leaf adapter in a test",
                                    ["target": target.name, "dependency": name]
                                )
                            )
                        }
                    }
                }
                return Lint.Rule.Observation(
                    findings: layers.findings + tests.findings,
                    coverage: layers.coverage == .measured ? tests.coverage : layers.coverage
                )
            }
        )
    }

    internal let productLeafAdapters: Swift::Set<Swift::String> = ["WebKit", "CloudKit", "AppKit", "UIKit", "SwiftUI"]

    extension Lint.Rule {
        public static let `main actor in root` = Lint.Rule(.`main actor in root`) { source in
            Lint.Rule.productSites(source) { place in
                guard place.shippedRoot else { return nil }
                var found: [Lint.Rule.Site] = []
                for token in source.tree.tokens(viewMode: .sourceAccurate) where token.text == "MainActor" {
                    guard token.previousToken(viewMode: .sourceAccurate)?.tokenKind == .atSign else { continue }
                    found.append(
                        Lint.Rule.Site(
                            token,
                            here: "`\(place.target)` writes `@MainActor`; remove it, and let an app leaf's target take the main actor."
                        )
                    )
                }
                return found
            }
        }
    }

    extension Lint.Rule {
        public static let `markup as text` = Lint.Rule(.`markup as text`) { source in
            Lint.Rule.productSites(source) { place in
                return `Product Markup Visitor`.found(in: source.tree).map { found in
                    Lint.Rule.Site(at: found.position, here: "`\(place.target)` writes \(found.text); build it with the DSL.")
                }
            }
        }
    }

    extension Lint.Rule {
        public static let `notification center` = Lint.Rule(.`notification center`) { source in
            Lint.Rule.productSites(source) { place in
                return `Product Notification Visitor`.found(in: source.tree, adapter: place.adapter).map { found in
                    Lint.Rule.Site(
                        at: found.position,
                        here: "`\(place.target)` uses \(found.text); only an adapter target that wraps a system notification "
                            + "observes one."
                    )
                }
            }
        }
    }

    extension Lint.Rule {
        public static let `word outside words` = Lint.Rule(.`word outside words`) { source in
            let swiftUI = source.tree.statements.flatMap { productImports($0.item) }.contains { node in
                node.path.first?.name.text == "SwiftUI"
            }
            return Lint.Rule.productSites(source) { place in
                guard !place.test, place.role != "Words", !place.target.hasSuffix("Test Support"), swiftUI else {
                    return nil
                }
                return `Product Word Visitor`.literals(in: source.tree).map { literal in
                    Lint.Rule.Site(
                        at: literal.position,
                        here: "`\(literal.callee)(\"\(literal.text)\")` in `\(place.target)` shows words of its own; take them "
                            + "from `<Product> Words`."
                    )
                }
            }
        }
    }

    extension Lint.Rule {
        public static let `capital type name` = Lint.Rule(.`capital type name`) { source in
            guard let place = ProductPlace(source), !place.test else { return [] }
            return source.tree.statements.compactMap { item -> Lint.Rule.Site? in
                guard let declaration = item.item.as(DeclSyntax.self), let name = Lint.Scope.Declaration.type(declaration)?.name.text,
                    name.count(where: \.isUppercase) >= 2, !name.contains(where: \.isLowercase)
                else { return nil }
                return Lint.Rule.Site(
                    declaration,
                    here: "Rename `\(name)`, or nest it in the type named for the product; a `typealias` may keep the capitals."
                )
            }
        }
    }

    extension Lint.Rule {
        public static let `preconcurrency import` = Lint.Rule(.`preconcurrency import`) { source in
            source.tree.statements.compactMap { item -> Lint.Rule.Site? in
                guard let declaration = item.item.as(ImportDeclSyntax.self),
                    let attribute = declaration.attributes.first(where: {
                        $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "preconcurrency"
                    })
                else { return nil }
                return Lint.Rule.Site(
                    attribute,
                    here: "`\(declaration.path.trimmedDescription)` is imported so; isolate what is not `Sendable` in the adapter "
                        + "named for the framework, and state its isolation."
                )
            }
        }
    }

    extension Lint.Rule {
        public static let `executable declaration` = Lint.Rule(.`executable declaration`) { source in
            guard let target = executableTarget(source) else { return nil }
            return source.tree.statements.compactMap { item -> Lint.Rule.Site? in
                guard let declaration = item.item.as(DeclSyntax.self) else { return nil }
                if declaration.is(ImportDeclSyntax.self) || declaration.is(VariableDeclSyntax.self)
                    || declaration.is(IfConfigDeclSyntax.self)
                {
                    return nil
                }
                if let attributes = declaration.asProtocol((any WithAttributesSyntax).self)?.attributes,
                    attributes.contains(where: { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "main" })
                {
                    return nil
                }
                let name =
                    declaration.asProtocol((any NamedDeclSyntax).self)?.name.text
                    ?? declaration.as(ExtensionDeclSyntax.self).map { "extension " + $0.extendedType.trimmedDescription }
                    ?? "\(declaration.kind)"
                return Lint.Rule.Site(declaration, here: "`\(name)` in `\(target)` belongs in a library target, where tests reach it.")
            }
        }
    }

    private func executableTarget(_ source: borrowing Lint.Source.Parsed) -> Swift::String? {
        let components = ManifestPackageSources.relative(source).split(separator: "/").map(Swift::String.init)
        if components.dropLast().contains("Hosts") { return "Hosts" }
        let outer = components.prefix { $0 != "Sources" }
        guard let target = components.dropFirst(outer.count).dropFirst().dropLast().first,
            let root = Lint.Rule.Scope.File.root(of: source)
        else { return nil }
        let folder = ([root] + outer).joined(separator: "/")
        guard ManifestPackageSources.graph(root: folder)?.target(named: target)?.kind == .executable else { return nil }
        return target
    }

    extension Lint.Rule {
        public static let `nested package` = Lint.Rule(
            .`nested package`,
            observe: { source, severity in
                let relative = ManifestPackageSources.relative(source).split(separator: "/").map(Swift::String.init)
                let nested = relative.count >= 2
                let linted = productRepositoryRoot(source)
                let folder =
                    nested
                    ? relative.dropLast().last
                    : linted.flatMap { $0.split(separator: "/").last.map(Swift::String.init) }.flatMap { $0 == "." ? nil : $0 }
                let root = nested ? linted : linted.map { $0 + "/.." }
                let leaf = nested ? linted.map { $0 + "/" + relative.dropLast().joined(separator: "/") } : linted
                return Lint.Rule.observation(manifest: source, severity: severity, identifier: "nested package") { graph in
                    guard productManifestIsLeaf(nested: nested, graph) else { return nil }
                    return productNestedPackageFindings(graph, leaf: folder.flatMap { Path::Path(checking: $0) }.map { File.Directory($0) })
                        + productNestedPackageDependentFindings(graph, root: root, leaf: leaf)
                }
            }
        )
    }

    internal func productNestedPackageFindings(
        _ graph: Package.Manifest.Declaration,
        leaf directory: File.Directory?
    ) -> [(position: AbsolutePosition, message: Swift::String)] {
        let definition = Lint.Definition.`nested package`
        let folder = directory?.path.portable
        guard let position = graph.position else { return [] }
        var findings: [(position: AbsolutePosition, message: Swift::String)] = []
        let heavy =
            graph.dependencies.contains { productHeavyPackages.contains($0.identity) }
            || graph.targets.contains { target in
                target.kind == .system
                    || target.edges.contains { edge in
                        guard case .product(let name, let package) = edge.reference else { return false }
                        return productIsHeavy(name, of: package)
                    }
            }
        if !heavy {
            findings.append((position, definition.rule.message(case: "nothing heavy", ["package": graph.name ?? folder ?? ""])))
        }
        let name = graph.name ?? ""
        let suffix = ["-app", "-server", "-film", "-cli", "-web"].first { name.hasSuffix($0) }
        let repository = graph.dependencies.first { $0.path == ".." }?.name
        var wanted: [Swift::String] = []
        if let repository {
            wanted = ["-app", "-server", "-film", "-cli", "-web"].map { Swift::String(repository.map { $0 == "." ? "-" : $0 }) + $0 }
        }
        if folder.map({ name != $0 }) == true || suffix == nil || (!wanted.isEmpty && !wanted.contains(name)) {
            let holder = folder == nil ? "leaf" : "folder"
            let rooted = repository == nil ? "an unnamed root" : "a named root"
            var values = ["package": name]
            values["folder"] = folder
            values["repository"] = repository.map { Swift::String($0.map { $0 == "." ? "-" : $0 }) }
            findings.append((position, definition.rule.message(case: "\(holder) of \(rooted)", values)))
        }
        return findings
    }

    internal func productRepositoryRoot(_ source: borrowing Lint.Source.Parsed) -> Swift::String? {
        if let root = Lint.Rule.Scope.File.root(of: source) { return root }
        let relative = ManifestPackageSources.relative(source)
        guard !relative.isEmpty, source.file.name.id == "./" + relative else { return nil }
        return "."
    }

    internal func productNestedPackageDependentFindings(
        _ graph: Package.Manifest.Declaration,
        root: Swift::String?,
        leaf: Swift::String?
    ) -> [(position: AbsolutePosition, message: Swift::String)] {
        guard let root, let leaf, let repository = graph.dependencies.first(where: { $0.path == ".." })?.name else {
            return []
        }
        return graph.dependencies.compactMap { dependency in
            guard dependency.path == nil else { return nil }
            let checkouts = [leaf + "/.build/checkouts/", root + "/.build/checkouts/", root + "/../"]
            guard let other = checkouts.lazy.compactMap({ ManifestPackageSources.graph(root: $0 + dependency.identity) }).first,
                other.dependencies.contains(where: { $0.identity == repository || $0.name == repository })
            else { return nil }
            return (
                dependency.position,
                Lint.Definition.`nested package`.rule.message(
                    case: "dependent of the root",
                    ["dependency": dependency.identity, "repository": repository]
                )
            )
        }
    }

    extension Lint.Rule {
        public static let `string catalog` = Lint.Rule(
            .`string catalog`,
            observe: { source, severity in
                guard let folder = Lint.Seam.Manifest.prefix(of: source.path) else {
                    return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
                }
                let catalogs: [(path: Swift::String, keys: [Swift::String]?)]
                var admitted: Swift::Set<Swift::String> = []
                if let root = Lint.Rule.Scope.File.root(of: source) {
                    let files = stringCatalogFiles(under: root, relative: folder + "Sources")
                    catalogs = files.filter { $0.hasSuffix(".xcstrings") }.map { path in
                        (path, [Lint.Rule.Scope.File.text(at: root + "/" + path)].compactMap { $0 }.flatMap(stringCatalogKeys))
                    }
                    for path in files where path.hasSuffix(".swift") {
                        guard let text = Lint.Rule.Scope.File.text(at: root + "/" + path), text.contains("import AppIntents") else {
                            continue
                        }
                        admitted.formUnion(stringCatalogLiterals(text))
                    }
                } else {
                    catalogs = source.index.documents.filter { $0.hasPrefix(folder) && $0.hasSuffix(".xcstrings") }.sorted()
                        .map { ($0, nil) }
                }
                let definition = Lint.Definition.`string catalog`
                var findings: [Diagnostic.Record] = []
                for catalog in catalogs {
                    let name = catalog.path.split(separator: "/").suffix(1).joined()
                    guard name != "InfoPlist.xcstrings", name != "AppShortcuts.xcstrings" else { continue }
                    guard let keys = catalog.keys else {
                        findings.append(
                            Manifest.record(
                                source,
                                severity: severity,
                                identifier: "string catalog",
                                message: definition.rule.message(
                                    here: "`\(catalog.path)` is a catalog of the interface; move its words into the `Words` target."
                                )
                            )
                        )
                        continue
                    }
                    for key in keys where !admitted.contains(key) {
                        findings.append(
                            Manifest.record(
                                source,
                                severity: severity,
                                identifier: "string catalog",
                                message: definition.rule.message(
                                    here: "`\(key)` in `\(catalog.path)` is no App Intents title; move it into the `Words` target."
                                )
                            )
                        )
                    }
                }
                return Lint.Rule.Observation(findings: findings, coverage: .measured)
            }
        )
    }

    private func productEntries(under root: Swift::String, relative: Swift::String) -> [Swift::String] {
        [Path::Path(checking: relative.isEmpty ? root : root + "/" + relative)].compactMap { $0 }.flatMap { Lint.Rule.Scope.File.entries(in: File.Directory($0)) }
    }

    private func stringCatalogFiles(under root: Swift::String, relative: Swift::String) -> [Swift::String] {
        var files: [Swift::String] = []
        for name in productEntries(under: root, relative: relative) {
            let path = relative + "/" + name
            if Lint.Rule.Scope.File.isDirectory(root + "/" + path) {
                guard !Lint.Rule.Scope.File.skipped.contains(name) else { continue }
                files += stringCatalogFiles(under: root, relative: path)
            } else {
                files.append(path)
            }
        }
        return files
    }

    private func stringCatalogKeys(_ text: Swift::String) -> [Swift::String] {
        guard let start = text.firstRange(of: "\"strings\"") else { return [] }
        var rest = text[start.upperBound...]
        var open: [Swift::Character] = []
        var keys: [Swift::String] = []
        var expectingKey = true
        while let character = rest.popFirst() {
            switch character {
            case "\"":
                let value = stringCatalogText(&rest)
                if open.count == 1, expectingKey { keys.append(value) }

            case "{", "[":
                open.append(character)
                expectingKey = true

            case "}", "]":
                _ = open.popLast()
                if open.isEmpty { return keys }

            case ":", ",": expectingKey = character == ","
            default: continue
            }
        }
        return keys
    }

    private func stringCatalogText(_ rest: inout Swift::Substring) -> Swift::String {
        var value = ""
        while let character = rest.popFirst(), character != "\"" {
            value.append(character == "\\" ? rest.popFirst() ?? character : character)
        }
        return value
    }

    private func stringCatalogLiterals(_ text: Swift::String) -> Swift::Set<Swift::String> {
        var literals: Swift::Set<Swift::String> = []
        var current: Swift::String?
        for character in text {
            if character == "\"" {
                if let value = current {
                    literals.insert(value)
                    current = nil
                } else {
                    current = ""
                }
            } else if character == "\n" {
                current = nil
            } else {
                current?.append(character)
            }
        }
        return literals
    }

    extension Lint.Rule {
        public static let `xcode package reference` = Lint.Rule(
            .`xcode package reference`,
            observe: { source, severity in
                let path = source.path.portable
                if path.hasSuffix(".pbxproj") {
                    return Lint.Rule.Observation(
                        findings: xcodePackageReferences(source.tree.description).map { reference in
                            Manifest.record(
                                source,
                                severity: severity,
                                identifier: "xcode package reference",
                                message: xcodePackageReferenceMessage(reference, project: path)
                            )
                        },
                        coverage: .measured
                    )
                }
                guard Manifest.isRoot(path: source.path), let root = Lint.Rule.Scope.File.root(of: source) else {
                    return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
                }
                var findings: [Diagnostic.Record] = []
                for project in xcodeProjects(under: root, relative: "") {
                    guard let text = Lint.Rule.Scope.File.text(at: root + "/" + project + "/project.pbxproj") else { continue }
                    for reference in xcodePackageReferences(text) {
                        findings.append(
                            Manifest.record(
                                source,
                                severity: severity,
                                identifier: "xcode package reference",
                                message: xcodePackageReferenceMessage(reference, project: project)
                            )
                        )
                    }
                }
                return Lint.Rule.Observation(findings: findings, coverage: .measured)
            }
        )
    }

    private func xcodePackageReferenceMessage(_ reference: Swift::String, project: Swift::String) -> Swift::String {
        Lint.Definition.`xcode package reference`.rule.message(
            here: "`\(project)` references `\(reference)`; take it as a dependency of the root's manifest."
        )
    }

    private func xcodePackageReferences(_ text: Swift::String) -> [Swift::String] {
        text.split(separator: "\n").compactMap { line -> Swift::String? in
            let trimmed = line.drop { $0 == " " || $0 == "\t" }
            guard trimmed.hasPrefix("relativePath = ") else { return nil }
            var value = Swift::String(trimmed.dropFirst("relativePath = ".count))
            if value.hasSuffix(";") { value.removeLast() }
            if value.hasPrefix("\""), value.hasSuffix("\""), value.count >= 2 { value = Swift::String(value.dropFirst().dropLast()) }
            return value == "." || value == ".." || value == "./" || value == "../" ? nil : value
        }
    }

    private func xcodeProjects(under root: Swift::String, relative: Swift::String) -> [Swift::String] {
        var projects: [Swift::String] = []
        for name in productEntries(under: root, relative: relative) {
            let path = relative.isEmpty ? name : relative + "/" + name
            guard Lint.Rule.Scope.File.isDirectory(root + "/" + path) else { continue }
            if name.hasSuffix(".xcodeproj") {
                projects.append(path)
            } else if !Lint.Rule.Scope.File.skipped.contains(name), !name.hasPrefix("."), name != "Sources", name != "Tests" {
                projects += xcodeProjects(under: root, relative: path)
            }
        }
        return projects
    }

    extension Lint.Rule {
        public static let `shell store` = Lint.Rule(
            .`shell store`,
            observe: { source, severity in
                Lint.Seam.Manifest.observation(of: source, severity: severity, identifier: "shell store") { manifest in
                    Lint.Rule.shellStoreFindings(manifest)
                }
            }
        )
    }

    extension Lint.Rule {
        internal static func shellStoreFindings(_ manifest: Lint.Seam.Manifest) -> [Lint.Seam.Manifest.Finding] {
            let leaf = shellLeaf(manifest)
            let composes = shellComposes(manifest)
            var findings: [Lint.Seam.Manifest.Finding] = []
            let targets = Lint.Seam.Manifest.targets(of: manifest).filter { !shellSpared($0) }
            for (target, dependencies) in manifest.dependencies.sorted(by: { $0.key < $1.key }) where targets.contains(target) {
                guard leaf || shellRoles.contains(where: { shell(target, is: $0) }) else { continue }
                if composes, shellOpensDatabase(dependencies) { continue }
                for dependency in dependencies where shell(dependency.name, is: "Store") {
                    let message = Lint.Definition.`shell store`.rule.message(
                        case: "store dependency",
                        ["target": target, "dependency": dependency.name]
                    )
                    findings.append(.init(node: dependency.node, message: message))
                }
            }
            return findings
        }

        internal static let shellRoles: [Swift::String] = ["App", "Command", "MCP", "Server"]

        internal static let shellLeaves: Swift::Set<Swift::String> = ["app", "server", "cli"]

        internal static func shell(_ target: Swift::String, is role: Swift::String) -> Swift::Bool {
            target == role || target.hasSuffix(" " + role)
        }

        internal static func shellSpared(_ target: Swift::String) -> Swift::Bool {
            shell(target, is: "Test Support") || shell(target, is: "Store")
        }

        internal static func shellLeaf(_ manifest: Lint.Seam.Manifest) -> Swift::Bool {
            shellLeafKind(manifest).map(shellLeaves.contains) == true
        }

        internal static let shellComposers: Swift::Set<Swift::String> = ["app", "server"]

        internal static let shellDrivers: Swift::Set<Swift::String> = ["PostgreSQL", "SQLite"]

        internal static func shellComposes(_ manifest: Lint.Seam.Manifest) -> Swift::Bool {
            shellLeafKind(manifest).map(shellComposers.contains) == true
        }

        internal static func shellOpensDatabase(_ dependencies: [Lint.Seam.Manifest.Dependency]) -> Swift::Bool {
            dependencies.contains { shellDrivers.contains($0.name) }
        }

        internal static func shellLeafKind(_ manifest: Lint.Seam.Manifest) -> Swift::String? {
            guard Lint.Seam.Role.isLeaf(manifest), let name = manifest.name else { return nil }
            return name.split(whereSeparator: { $0 == "-" || $0 == "." || $0 == "_" }).last.map { $0.lowercased() }
        }
    }
#endif
