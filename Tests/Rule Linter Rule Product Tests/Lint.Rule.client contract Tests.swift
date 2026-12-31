#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `client contract Tests` {
            @Test
            func `a principal, a closure output and any Error are each flagged`() {
                let findings = Lint.Rule.`client contract`.findings(
                    """
                    extension Census.Survey {
                        @Interface
                        public struct Client: Client.Interface {
                            public protocol Interface {
                                func open(session: Session.ID) async throws(Failure) -> Survey
                                func follow(question: Question.ID) async throws(Failure) -> (Answer) -> Void
                                func ask(_ question: Question) async throws(any Error) -> Answer
                            }
                        }
                    }
                    """,
                    at: "Sources/Census/Census.Survey.Client.swift"
                )
                #expect(findings.count == 3)
                #expect(findings.first?.message.contains("takes the principal `session: Session.ID`") == true)
            }

            @Test
            func `a struct not named for a client, or without @Interface, is not judged`() {
                let findings = Lint.Rule.`client contract`.findings(
                    """
                    public struct Client {
                        public protocol Interface { func open(user: User.ID) async throws -> Survey }
                    }
                    @Interface
                    public struct Mail: Mail.Interface {
                        public protocol Interface { func send(to user: User.ID, file: URL) async throws }
                    }
                    """,
                    at: "Sources/Census/Census.Mail.swift"
                )
                #expect(findings.isEmpty)
            }

            @Test
            func `every parameter, result and failure that cannot be coded is flagged with its reason`() {
                let observation = Lint.Rule.`client contract`.observation(
                    """
                    @Interface public struct CensusClient { protocol Interface {
                     func a(principal: String) async throws(F) -> A
                     func b(id: User.ID, _ maker: Int) throws(F)
                     func c(_ body: () -> Void) throws(F) -> any Error
                     func d(url: URL, path: FilePath, file: File.Path, other: [Swift.Error], some: some Error) throws(F) -> () -> Void
                     func e(id: Int) throws
                     func f() throws(any Error)
                     func g() throws(Swift.Error)
                     func h() throws(Error)
                     func i(url: Foundation.URL, a: Kit.File.Path)
                     func j(users: [User], x: ()) async
                    } }
                    @Interface public struct Census { protocol Interface { func a() throws } }
                    public struct OtherClient { protocol Interface { func a() throws } }
                    @Kit.Interface public struct ThirdClient { protocol Interface { func a() throws; var b: Int { get } } }
                    """,
                    at: "Sources/Census/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (2, "`CensusClient.a` takes the principal `principal: String`"),
                        (3, "`CensusClient.b` takes the principal `id: User.ID`"),
                        (3, "`CensusClient.b` takes the principal `maker: Int`"),
                        (4, "`CensusClient.c` takes a closure (`body`)"),
                        (4, "`CensusClient.c` gives `any Error`"),
                        (5, "`CensusClient.d` takes a file address (`url`)"),
                        (5, "`CensusClient.d` takes a file address (`path`)"),
                        (5, "`CensusClient.d` takes a file address (`file`)"),
                        (5, "`CensusClient.d` takes `any Error` (`some`)"),
                        (5, "`CensusClient.d` gives a closure"),
                        (6, "`CensusClient.e` throws `any Error`"),
                        (7, "`CensusClient.f` throws `any Error`"),
                        (8, "`CensusClient.g` throws `any Error`"),
                        (9, "`CensusClient.h` throws `any Error`"),
                        (10, "`CensusClient.i` takes a file address (`a`)"),
                        (11, "`CensusClient.j` takes the principal `users: [User]`"),
                        (15, "`ThirdClient.a` throws `any Error`"),
                    ]) == []
                )
            }
        }
    }
#endif
