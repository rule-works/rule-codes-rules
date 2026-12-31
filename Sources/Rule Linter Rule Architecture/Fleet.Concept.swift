#if Command
    package import Path
    internal import Lint
    internal import Lint_Place
    public import Fleet

    extension Fleet {
        public enum Concept {}
    }

    extension Fleet.Concept {
        package static let values: [Swift::String: Swift::String] = [
            "path": "File.Path",
            "filepath": "File.Path",
            "directory": "File.Directory",
            "folder": "File.Directory",
            "iban": "ISO_13616_1.IBAN",
            "url": "RFC_3986.URI",
            "digest": "NIST.FIPS.`180`.Digest",
            "sha256": "NIST.FIPS.`180`.Digest",
            "email": "EmailAddress",
            "uuid": "IETF.RFC.`9562`.UUID",
            "language": "IETF.RFC.`5646`.Tag",
            "lang": "IETF.RFC.`5646`.Tag",
            "country": "ISO.`3166`.`1`.Code",
            "date": "ISO.`8601`.`1`.CalendarDate",
            "timestamp": "RFC_3339.DateTime",
            "host": "RFC_3986.URI.Host",
            "domain": "Domain",
            "mimetype": "RFC_9110.MediaType",
            "mediatype": "RFC_9110.MediaType",
            "contenttype": "RFC_9110.MediaType",
            "version": "Version",
            "uri": "RFC_3986.URI",
            "link": "RFC_3986.URI",
            "file": "Path",
            "filename": "Path.Component",
            "checksum": "NIST.FIPS.`180`.Digest",
            "created": "RFC_3339.DateTime",
            "createdat": "RFC_3339.DateTime",
            "modified": "RFC_3339.DateTime",
            "published": "RFC_3339.DateTime",
            "expires": "RFC_3339.DateTime",
            "currency": "ISO_4217.Code",
            "repository": "GitHub.Repository.Slug",
            "commit": "Git.Object.ID",
            "revision": "Git.Object.ID",
            "sha": "Git.Object.ID",
            "ref": "Git.Ref.Name",
            "branch": "Git.Ref.Name",
            "product": "Package.Product.Name",
        ]

        package static let numbers: [Swift::String: Swift::String] = [
            "port": "RFC_3986.URI.Port",
            "exitstatus": "Process.Status",
            "exitcode": "Process.Status",
        ]

        package static let text: Swift::Set<Swift::String> = [
            "ContentDisposition.filename",
            "Diagnostic.File.filename",
            "ISO.`9945`.Kernel.Socket.Address.Info.List.host",
            "WHATWG.HTML.Download.Attribute.filename",
            "WindowsRootInfo.host",
            "MCP.Server.version",
            "Fleet.Source.Check.Observation.file",
            "Fleet.Source.Policy.path",
            "Fleet.Source.Repair.Evidence.file",
            "Fleet.Source.Repair.Evidence.ID.file",
            "Fleet.Source.Repair.Proposal.Edit.path",
            "Fleet.Source.Repaired.Declined.file",
        ]

        package static func owner(of name: Swift::String, in concepts: [Swift::String: Swift::String] = values) -> Swift::String? {
            let words = Self.words(of: name)
            for start in words.indices {
                if let owner = concepts[words[start...].joined()] { return owner }
            }
            return nil
        }

        package static func isCodeBlock(_ declaration: Swift::String) -> Swift::Bool {
            let words = declaration.split(separator: ".").flatMap { Self.words(of: Swift::String($0)) }
            return zip(words, words.dropFirst()).contains { $0 == ("code", "block") }
        }

        package static func isNamePath(
            _ name: Swift::String,
            isList: Swift::Bool,
            in declaration: Swift::String,
            besideModule: Swift::Bool
        ) -> Swift::Bool {
            let words = Self.words(of: name)
            guard words.last == "path" else { return false }
            if let kind = words.dropLast().last { return Self.named.contains(kind) }
            if isList || besideModule { return true }
            let owner = declaration.split(separator: ".").flatMap { Self.words(of: Swift::String($0)) }
            return owner.last.map { ["declaration", "symbol"].contains($0) } == true
                || owner.suffix(2) == ["json", "path"] || owner.suffix(2) == ["json", "pointer"]
        }

        private static let named: Swift::Set<Swift::String> = ["coding", "declaration", "json", "key", "member", "symbol"]

        package static func words(of name: Swift::String) -> [Swift::String] {
            Lint.Syntax.Identifier.words(of: name)
        }

        package static let types: [Swift::String: Swift::String] = [
            "Path": "Path",
            "Keychain": "Keychain",
        ]

        package static let functions: [Swift::String: Swift::String] = [
            "SecItemAdd": "Keychain Security",
            "SecItemCopyMatching": "Keychain Security",
            "SecItemDelete": "Keychain Security",
            "SecItemUpdate": "Keychain Security",
        ]

        package static let leaves: [Swift::String] = [" SQL", " Schema", " Command", " CLI", " MCP", " Integration"]

        package static func isLeaf(_ file: Path::Path) -> Swift::Bool {
            guard let target = target(of: file) else { return true }
            return Self.leaves.contains { target.hasSuffix($0) }
        }

        package static func isWords(_ file: Path::Path) -> Swift::Bool {
            target(of: file)?.hasSuffix(" Words") == true
        }

        package static func target(of file: Path::Path) -> Swift::String? {
            let filePath = file.portable
            let directories = filePath.split(separator: "/", omittingEmptySubsequences: true).dropLast()
            guard let anchor = directories.lastIndex(of: "Sources"), anchor + 1 < directories.endIndex else { return nil }
            guard !directories.contains("Tests") else { return nil }
            return Swift::String(directories[anchor + 1])
        }
    }
#endif
