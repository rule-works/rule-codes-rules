#if Command
    import Lint
    import Lint_Place
    import Lint_Rule
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `stored task Tests` {
            @Test
            func `a stored task that no deinit cancels is flagged in a class and an actor`() {
                let observation = Lint.Rule.`stored task`.observation(
                    """
                    class A { var a: Task<Void, Never>?; var b: Task?; var c = Task { x }; var d = Task(priority: .low) { x }; var e = Task.detached { x }; var f: Task = x; var g = 1; var h: TaskGroup<Int>
                     static var i = Task { x }; var j: Task<Void, Never> { x }; var (k, l) = (Task { x }, 1) }
                    actor B { let a = Task { x }; let b = Task { x }, c = Task { x }; deinit { a.cancel(); c?.cancel() } }
                    struct C { var a = Task { x } }
                    class D { var a: Task<Void, Never>?; deinit }
                    """,
                    at: "Sources/Census/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "`A` stores `a` and no `deinit` cancels it"),
                        (1, "`A` stores `b` and no `deinit` cancels it"),
                        (1, "`A` stores `c` and no `deinit` cancels it"),
                        (1, "`A` stores `d` and no `deinit` cancels it"),
                        (1, "`A` stores `e` and no `deinit` cancels it"),
                        (1, "`A` stores `f` and no `deinit` cancels it"),
                        (3, "`B` stores `b` and no `deinit` cancels it"),
                        (5, "`D` stores `a` and no `deinit` cancels it"),
                    ]) == []
                )
            }

            @Test
            func `the controls hold`() {
                for outcome in Lint.Rule.`stored task`.outcomes() {
                    #expect(outcome.holds, "\(outcome)")
                }
            }
        }
    }
#endif
