#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule_Linter_Rule_Product
    import Testing

    @Suite
    struct `Lint.Rule.Product.Root.Type Tests` {
        @Suite struct Unit {}
    }

    extension `Lint.Rule.Product.Root.Type Tests`.Unit {
        @Test
        func `product root type controls hold`() {
            for outcome in Lint.Rule.`product root type`.outcomes() {
                #expect(outcome.holds, "\(outcome)")
            }
        }

        @Test
        func `a type at the top of a target is flagged, also under a condition, unless it has the name of the target`() {
            let observation = Lint.Rule.`product root type`.observation(
                """
                print("x")
                public struct Flame {}
                open class Wind {}
                package enum Sky {}
                struct Inner {}
                public struct The {}
                public enum `The_Kite` {}
                public struct _Hidden {}
                #if os(Linux)
                public actor Tail {}
                #else
                public protocol Head {}
                #endif
                #if DEBUG
                #endif
                extension Flame { public struct Ash {} }
                """,
                at: "Sources/The Kite/A.swift"
            )
            #expect(observation.applicability == .applicable)
            #expect(
                observation.findings.differing(from: [
                    (2, " `The Kite` declares bare top-level type `Flame`"),
                    (3, " `The Kite` declares bare top-level type `Wind`"),
                    (4, " `The Kite` declares bare top-level type `Sky`"),
                    (10, " `The Kite` declares bare top-level type `Tail`"),
                    (12, " `The Kite` declares bare top-level type `Head`"),
                ]) == []
            )
        }

        @Test
        func `a type outside the sources is not flagged`() {
            let observation = Lint.Rule.`product root type`.observation(
                """
                public struct Flame {}
                """,
                at: "Hosts/The Kite/A.swift"
            )
            #expect(observation.applicability == .applicable)
            #expect(observation.findings.map(\.message) == [])
        }

        @Test
        func `a type in a file without a target is not flagged`() {
            let observation = Lint.Rule.`product root type`.observation(
                """
                public struct Flame {}
                """,
                at: "Sources/A.swift"
            )
            #expect(observation.applicability == .applicable)
            #expect(observation.findings.map(\.message) == [])
        }

        @Test
        func `a type of a macro target is not flagged`() {
            let observation = Lint.Rule.`product root type`.observation(
                """
                public struct Flame {}
                """,
                at: "Sources/The Kite Macros/A.swift"
            )
            #expect(observation.applicability == .applicable)
            #expect(observation.findings.map(\.message) == [])
        }
    }
#endif
