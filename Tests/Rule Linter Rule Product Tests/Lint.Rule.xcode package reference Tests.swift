#if Command
    import Lint
    import Lint_Place
    import Lint_Rule
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `xcode package reference Tests` {
            @Test
            func `every package reference of a project except its own folder is flagged`() {
                let observation = Lint.Rule.`xcode package reference`.observation(
                    """
                    	relativePath = "../../sqlite";
                      relativePath = ..;
                    relativePath = ../;
                    relativePath = "./";
                    relativePath = "";
                    relativePath = "
                    relativePath = near
                    path = far;
                    """,
                    at: "app/Census.xcodeproj/project.pbxproj"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "`app/Census.xcodeproj/project.pbxproj` references `../../sqlite`"),
                        (1, "`app/Census.xcodeproj/project.pbxproj` references ``"),
                        (1, #"`app/Census.xcodeproj/project.pbxproj` references `"`"#),
                        (1, "`app/Census.xcodeproj/project.pbxproj` references `near`"),
                    ]) == []
                )
            }

            @Test
            func `the projects beside the sources are found, and those in the sources, the tests and hidden folders are not`() throws {
                let observation = try Lint.Rule.`xcode package reference`.observation(
                    """
                    let package = Package(name: "census")
                    """,
                    at: "Package.swift",
                    beside: [
                        "app/Census.xcodeproj/project.pbxproj": """
                        relativePath = ../../sqlite;
                        """,
                        "Top.xcodeproj/project.pbxproj": """
                        relativePath = ../far;
                        """,
                        "Bare.xcodeproj/other": """
                        relativePath = ../far;
                        """,
                        "Sources/A.xcodeproj/project.pbxproj": """
                        relativePath = ../far;
                        """,
                        "Tests/A.xcodeproj/project.pbxproj": """
                        relativePath = ../far;
                        """,
                        ".hidden/A.xcodeproj/project.pbxproj": """
                        relativePath = ../far;
                        """,
                        ".build/A.xcodeproj/project.pbxproj": """
                        relativePath = ../far;
                        """,
                    ]
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "`Top.xcodeproj` references `../far`"),
                        (1, "`app/Census.xcodeproj` references `../../sqlite`"),
                    ]) == []
                )
            }

            @Test
            func `the manifest of a leaf finds no projects`() throws {
                let observation = try Lint.Rule.`xcode package reference`.observation(
                    """
                    let package = Package(name: "census")
                    """,
                    at: "app/Package.swift",
                    beside: [
                        "app/Census.xcodeproj/project.pbxproj": """
                        relativePath = ../../sqlite;
                        """
                    ]
                )
                #expect(observation.applicability == .inapplicable)
            }

            @Test
            func `a manifest without a folder on disk finds no projects`() {
                let observation = Lint.Rule.`xcode package reference`.observation(
                    """
                    let package = Package(name: "census")
                    """,
                    at: "Package.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }

            @Test
            func `the controls hold`() {
                for outcome in Lint.Rule.`xcode package reference`.outcomes() {
                    #expect(outcome.holds, "\(outcome)")
                }
            }
        }
    }
#endif
