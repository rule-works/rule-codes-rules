#if Command
    import Foundation

    enum Gitignore {
        static let kinds = [
            "checks", "dotfiles", "fork", "generator", "interface", "legal", "package", "product", "profile", "reproducers", "rule", "scaffold", "skills", "tap",
        ]

        static func file(_ kind: String) -> String {
            URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
                .appendingPathComponent("canon/gitignore-\(kind).txt").path
        }

        static func text(_ kind: String) throws -> String {
            try String(contentsOfFile: file(kind), encoding: .utf8)
        }
    }
#endif
