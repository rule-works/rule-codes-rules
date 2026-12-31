#if Command
    import Fleet
    import Fleet_Command
    import Fleet_Policy
    import Rule_Policy

    await Fleet.Application.run(under: .rule(identity: .built))
#else
    fatalError("rule was built without its command: build it with --traits Command")
#endif
