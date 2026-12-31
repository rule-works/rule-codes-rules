#if Command
    internal import File_System
    internal import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Path

    extension Lint.SQL {
        public enum Migration {}
    }

    extension Lint.SQL.Migration {
        internal static let lock: Swift::String = "Migrations.lock"

        internal static func isLocked(_ file: Swift::String, by lock: Swift::String) -> Swift::Bool {
            guard let version = version(of: file) else { return false }
            return lock.split(whereSeparator: \.isNewline).contains { line in
                let fields = line.split(whereSeparator: \.isWhitespace)
                return fields.count >= 3 && fields[fields.count - 2] == version
            }
        }

        internal static func lock(beside source: borrowing Lint.Source.Parsed) -> Swift::String? {
            guard let root = Lint.Rule.Scope.File.root(of: source) else { return nil }
            let path = source.path.portable
            guard let slash = path.lastIndex(of: "/") else { return nil }
            return Lint.Rule.Scope.File.text(at: root + "/" + path[..<slash] + "/" + lock)
        }

        internal static func isShared(_ source: borrowing Lint.Source.Parsed) -> Swift::Bool {
            guard let root = Lint.Rule.Scope.File.root(of: source), let directory = File.Path(checking: root).map({ File.Directory($0) }) else { return false }
            let folders = Lint.Rule.Scope.File.entries(in: directory).filter { name in
                !Lint.Rule.Scope.File.skipped.contains(name) && Lint.Rule.Scope.File.isDirectory(root + "/" + name)
            }
            return ([root] + folders.map { root + "/" + $0 }).contains { folder in
                Lint.Rule.Scope.File.text(at: folder + "/Package.swift").map(namesPostgreSQL) ?? false
            }
        }

        internal static func namesPostgreSQL(_ manifest: Swift::String) -> Swift::Bool {
            manifest.contains("/postgresql\"") || manifest.contains("/postgresql.git\"") || manifest.contains("package: \"postgresql\"")
        }

        private static func version(of file: Swift::String) -> Swift::Substring? {
            let name = file.split(separator: "/").last ?? ""
            let stem = name.hasSuffix(".swift") ? name.dropLast(6) : name
            let digits = stem.reversed().prefix { $0.isASCII && $0.isNumber }
            guard !digits.isEmpty else { return nil }
            return stem.suffix(digits.count)
        }
    }
#endif
