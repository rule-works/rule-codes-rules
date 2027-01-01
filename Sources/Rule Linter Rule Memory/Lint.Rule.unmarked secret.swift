#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions

    extension Lint.Rule {
        public static let `unmarked secret` = Lint.Rule(.`unmarked secret`, default: .note) { source in
            MemoryUnmarkedSecretVisitor.sites(in: source.tree, index: source.index)
        }
    }
#endif
