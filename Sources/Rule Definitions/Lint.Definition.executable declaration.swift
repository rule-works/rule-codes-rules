#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `executable declaration`: Self {
            Self(
                Rule(
                    "executable declaration",
                    statement: "an executable target holds only its entry point, the `@main` type or the top-level code of `main.swift`.",
                    reason: nil,
                    basis: .judgement("R8"),
                    fix: nil,
                    check: .detector(
                        sees: "in a file of an executable target or under `Hosts/`, a top-level declaration that is not an import, "
                            + "a variable, a conditional block or the `@main` type",
                        repair: .cheap
                    )
                ),
                applies: .hostOrSourceTarget,
                examples: [
                    .breach(
                        "beside the entry point",
                        at: "Hosts/census/Main.swift",
                        count: 3,
                        "import Census\n@main struct Main { static func main() async { await serve(Census.routes) } }\n"
                            + "struct Routes {}\nfunc serve(_ routes: Routes) async {}\nextension Census.Page { var path: String { \"\" } }"
                    ),
                    .passes(
                        "the entry point alone",
                        at: "Hosts/census/main.swift",
                        "import Census\nlet server = Census.Server()\nawait server.run()"
                    ),
                    .passes(
                        "an app with its scene body",
                        at: "Hosts/Noticeboard/App.swift",
                        "import SwiftUI\n@main struct App: SwiftUI.App { var body: some Scene { WindowGroup { Text(\"\") } } }"
                    ),
                    .outside(
                        "a library target",
                        at: "Sources/Census/Routes.swift",
                        "struct Routes {}"
                    ),
                ]
            )
        }
    }
#endif
