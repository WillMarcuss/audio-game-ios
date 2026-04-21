import SwiftUI

struct ContentView: View {
    @StateObject private var speechManager = SpeechManager()
    @StateObject private var gameEngine = GameEngine()

    var body: some View {
        VStack(spacing: 20) {
            Text("Audio Game MVP")
                .font(.largeTitle)
                .bold()

            Text("Status: \(speechManager.authorizationStatus)")
                .font(.subheadline)

            Text("Game says:")
                .font(.headline)

            Text(speechManager.gameMessage)
                .padding()
                .frame(maxWidth: .infinity)
                .background(Color.gray.opacity(0.15))
                .cornerRadius(12)

            Text("Recognized speech:")
                .font(.headline)

            Text(speechManager.recognizedText.isEmpty ? "Nothing yet" : speechManager.recognizedText)
                .padding()
                .frame(maxWidth: .infinity)
                .background(Color.blue.opacity(0.1))
                .cornerRadius(12)

            Button("Start Game") {
                let opening = gameEngine.startGame()
                speakAndContinue(opening)
            }
            .buttonStyle(.borderedProminent)

            Button(speechManager.isListening ? "Stop Listening" : "Listen Again") {
                if speechManager.isListening {
                    speechManager.finishListening()
                } else {
                    listenForCommand()
                }
            }
            .buttonStyle(.bordered)

            Spacer()
        }
        .padding()
    }

    private func listenForCommand() {
        speechManager.startListening { text in
            let response = gameEngine.handleCommand(text)
            speakAndContinue(response)
        }
    }

    private func speakAndContinue(_ message: String) {
        speechManager.speak(message) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                // Only listen again if the game is still expecting input
                if gameEngine.state == .waitingForChoice {
                    listenForCommand()
                }
            }
        }
    }
}
