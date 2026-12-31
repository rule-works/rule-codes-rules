#if Command
    internal import Git
    internal import Path
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import Package
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Seam.Manifest {

        internal struct Visitor {
            var manifest = Lint.Seam.Manifest()
            private let reader: Package::Package.Manifest.Reader

            init(in tree: SourceFileSyntax) {
                reader = Package::Package.Manifest.Reader(of: tree)
                for call in Package::Package.Manifest.Call.all(in: tree) {
                    visit(call)
                }
            }
        }
    }

    extension Lint.Seam.Manifest.Visitor {
        private mutating func visit(_ call: Package::Package.Manifest.Call) {
            if call.isPackage {
                manifest.name = text(of: "name", in: call)
                manifest.anchor = Syntax(call.syntax)
            }
            if let factory = call.factory { record(factory, call) }
        }

        private mutating func record(_ factory: Swift::String, _ call: Package::Package.Manifest.Call) {
            switch factory {
            case "target", "executableTarget", "testTarget":
                guard call.argument("name") != nil, !call.isDependency else { return }
                guard let name = text(of: "name", in: call) else {
                    manifest.unsupported = "a target whose name is neither a string literal nor a constant of an extension of String"
                    return
                }
                switch factory {
                case "target": manifest.libraries.insert(name)
                case "executableTarget": manifest.executables.insert(name)
                default: manifest.tests.insert(name)
                }
                if let path = text(of: "path", in: call) { manifest.paths[name] = path }
                manifest.dependencies[name] = dependencies(of: call)
                manifest.declarations[name] = Syntax(call.syntax)

            case "package":
                guard let address = reader.address(of: call) else { return }
                if case .registry = address { return }
                manifest.packages.append(
                    Lint.Seam.Manifest.Package(
                        identity: text(of: "name", in: call) ?? address.identity,
                        url: address.location,
                        path: address.path,
                        node: Syntax(call.syntax)
                    )
                )

            case "executable":
                manifest.executables.formUnion((call.elements("targets") ?? []).compactMap(reader.text))

            default:
                break
            }
        }

        private func dependencies(of call: Package::Package.Manifest.Call) -> [Lint.Seam.Manifest.Dependency] {
            (call.elements("dependencies") ?? []).compactMap { element in
                let node = Syntax(element)
                let expression = reader.dependency(element)
                if let name = reader.text(expression) {
                    return Lint.Seam.Manifest.Dependency(name: name, package: nil, node: node)
                }
                guard let call = Package::Package.Manifest.Call(expression), let name = text(of: "name", in: call) else { return nil }
                return Lint.Seam.Manifest.Dependency(name: name, package: text(of: "package", in: call), node: node)
            }
        }

        private func text(of label: Swift::String, in call: Package::Package.Manifest.Call) -> Swift::String? {
            call.argument(label).flatMap(reader.text)
        }
    }
#endif
