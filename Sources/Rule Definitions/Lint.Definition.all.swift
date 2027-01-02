#if Command
    public import Lint_Place
    internal import Lint_Rule_Definitions

    extension Lint.Definition {
        public static var all: [Self] {
            [
                adapter,
                allocation,
                architecture,
                byte,
                cardinal,
                closure,
                concurrency,
                conversion,
                feature,
                foundation,
                framework,
                idiom,
                [.`bounded index static capacity`, .`sli literal`, .`task sleep`],
                manifest,
                memory,
                [.`carrier column bound`, .`clone-less box`],
                naming,
                platform,
                product,
                rawValue,
                seam,
                sql,
                structure,
                testing,
                `throws`,
                [.`lifecycle typealias review`],
                `try`,
                unchecked,
                universal,
                view,
            ].flatMap(\.self)
        }
    }
#endif
