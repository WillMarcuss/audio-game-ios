import Foundation
import Combine

enum GameState {
    case idle
    case waitingForChoice
    case finished
}

final class GameEngine: ObservableObject {
    @Published var state: GameState = .idle
    @Published var score: Int = 0

    private var questionIndex: Int = 0

    private let questions: [(question: String, correct: String)] = [
        ("Which planet is known as the red planet? Say A for Mars, B for Venus, or C for Jupiter.", "a"),
        ("Which animal barks? Say A for cat, B for dog, or C for fish.", "b"),
        ("What color is the sky on a clear day? Say A for green, B for blue, or C for red.", "b")
    ]

    func startGame() -> String {
        state = .waitingForChoice
        score = 0
        questionIndex = 0
        return "Welcome to Audio Trivia. " + questions[questionIndex].question
    }

    func handleCommand(_ input: String) -> String {
        let cleaned = normalize(input)

        switch state {
        case .idle:
            return "Say start game to begin."

        case .waitingForChoice:
            if cleaned == "repeat" {
                return questions[questionIndex].question
            }

            let correctAnswer = questions[questionIndex].correct

            if cleaned == correctAnswer {
                score += 1
                questionIndex += 1

                if questionIndex >= questions.count {
                    state = .finished
                    return "Correct. You finished the game with a score of \(score) out of \(questions.count). Say start game to play again."
                } else {
                    return "Correct. Next question. " + questions[questionIndex].question
                }
            } else if cleaned == "a" || cleaned == "b" || cleaned == "c" {
                questionIndex += 1

                if questionIndex >= questions.count {
                    state = .finished
                    return "Not quite. Game over. Your score is \(score) out of \(questions.count). Say start game to play again."
                } else {
                    return "Not quite. Next question. " + questions[questionIndex].question
                }
            } else {
                return "I did not catch that. Please say A, B, C, or repeat."
            }

        case .finished:
            if cleaned == "start" {
                return startGame()
            } else {
                return "Game over. Say start game to play again."
            }
        }
    }

    private func normalize(_ input: String) -> String {
        let text = input.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)

        if text == "a" || text.contains("option a") || text.contains("mars") || text.contains("maher") || text.contains("cat") || text.contains("hey") {
            return "a"
        }
        if text == "b" || text.contains("option b") || text.contains("venus") || text.contains("dog") || text.contains("blue") || text.contains("be") || text.contains("bee") {
            return "b"
        }
        if text == "c" || text.contains("option c") || text.contains("jupiter") || text.contains("fish") || text.contains("red") || text.contains("see") || text.contains("sea") || text.contains("seat") {
            return "c"
        }
        if text.contains("repeat") {
            return "repeat"
        }
        if text.contains("start") {
            return "start"
        }

        return "unknown"
    }
}
