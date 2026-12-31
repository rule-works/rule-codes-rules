#if Command
    package import Path
    package import Lint
    package import Lint_Place
    package import Package
    internal import Fleet
    package import Fleet_Manifest
    internal import SwiftParser
    internal import SwiftSyntax
    internal import Synchronization

    extension Manifest {
        package static func concept(of name: Package.Name) -> Package.Concept {
            if let namespace = Fleet.Repository.Name.namespace(name.underlying) {
                return Package.Concept(Package.Name(_unchecked: namespace))
            }
            return ManifestVendor(name)?.concept ?? Package.Concept(name)
        }

        package static func concepts(of name: Package.Name) -> [Package.Concept] {
            let vendor = Fleet.Repository.Name.vendor(name.underlying).map { Package.Concept(Package.Name(_unchecked: $0)) }
            return [concept(of: name)] + (vendor.map { [$0] } ?? [])
        }

        package static func isRoot(path file: Path::Path) -> Swift::Bool {
            let path = file.portable
            return path.split(separator: "/").filter { $0 != "." } == ["Package.swift"]
        }

        package static func isUpstream(_ license: Lint.Source.Index.License) -> Swift::Bool {
            guard case .text(let text) = license else { return false }
            if let known = upstream.withLock({ $0[text] }) { return known }
            let found =
                !manifestLicenseNormalized(text).contains(manifestLicenseCanonical)
                && manifestLicenseNamesUpstreamHolder(text)
            upstream.withLock { $0[text] = found }
            return found
        }

        // SAFETY: guards the verdict on each license text, asked by synchronous lint rule checks for every file.
        private static let upstream = Mutex<[Swift::String: Swift::Bool]>([:])

        package static func record(
            _ source: borrowing Lint.Source.Parsed,
            severity: Diagnostic.Severity,
            identifier: Swift::String,
            message: Swift::String
        ) -> Diagnostic.Record {
            Diagnostic.Record(
                location: Source.Location(fileID: source.file.name.id, filePath: source.file.name.path, line: 1, column: 1),
                severity: severity,
                identifier: identifier,
                message: message
            )
        }

        package static func isRoot(_ source: borrowing Lint.Source.Parsed) -> Swift::Bool {
            !ManifestPackageSources.relative(source).contains("/")
        }

        package static func target(ofPath file: Path::Path) -> Swift::String? {
            let path = file.portable
            let directories = path.split(separator: "/").dropLast().map(Swift::String.init)
            guard !directories.contains("Tests"),
                let sources = directories.lastIndex(of: "Sources"), sources + 1 < directories.count
            else { return nil }
            return directories[sources + 1]
        }
    }
#endif
