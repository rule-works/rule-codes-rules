#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest

    extension Lint.Rule {
        public static let `real clock` = Lint.Rule(.`real clock`, default: .error) { source in
            guard let test = Manifest.Test(source), !test.live else { return [] }
            return `Testing Real Clock`(in: source.tree).found()
        }
    }
#endif
