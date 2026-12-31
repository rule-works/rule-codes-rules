#if Command
    internal import SwiftSyntax

    internal func memoryTriviaHasAdjacentComment(
        _ trivia: Trivia,
        matching isWanted: (Swift::String) -> Swift::Bool
    ) -> Swift::Bool {
        var endsLine = false
        for piece in Swift::Array(trivia).reversed() {
            switch piece {
            case .newlines(let count), .carriageReturns(let count), .carriageReturnLineFeeds(let count):
                if count > 1 || endsLine { return false }
                endsLine = true

            case .lineComment(let text):
                endsLine = false
                let trimmed = text.dropFirst(2)
                let body = trimmed.drop(while: { $0 == " " || $0 == "\t" })
                if isWanted(Swift::String(body)) {
                    return true
                }
                continue

            case .docLineComment, .docBlockComment, .blockComment:
                endsLine = false
                continue

            case .spaces, .tabs:
                continue

            default:
                continue
            }
        }
        return false
    }

    internal func memoryAssignments(in sequence: SequenceExprSyntax) -> [(target: ExprSyntax, value: ExprSyntax)] {
        var found: [(target: ExprSyntax, value: ExprSyntax)] = []
        var previous: ExprSyntax?
        var target: ExprSyntax?
        for element in sequence.elements {
            if let target { found.append((target, element)) }
            target = element.is(AssignmentExprSyntax.self) ? previous : nil
            previous = element
        }
        return found
    }
#endif
