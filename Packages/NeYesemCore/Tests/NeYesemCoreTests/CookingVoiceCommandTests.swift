import Testing
@testable import NeYesemCore

@Suite("Cooking voice commands")
struct CookingVoiceCommandTests {
    @Test("Recognised words map to commands", arguments: [
        ("ileri", CookingVoiceCommand.next), ("Sonrakine geç", .next), ("devam", .next),
        ("Geri", .previous), ("öncekine dön", .previous),
        ("tekrar", .repeatStep), ("bir daha tekrarla", .repeatStep)
    ])
    func words(text: String, command: CookingVoiceCommand) {
        #expect(CookingVoiceCommand.latest(in: text) == command)
    }

    @Test("The latest command wins; old words outside the window are ignored")
    func latestWins() {
        #expect(CookingVoiceCommand.latest(in: "ileri ileri geri") == .previous)
        #expect(CookingVoiceCommand.latest(in: "ileri dedim ama şimdi sadece bekliyorum") == nil)
    }

    @Test("Ordinary speech is not a command")
    func noCommand() {
        #expect(CookingVoiceCommand.latest(in: "domatesler çok güzel olmuş") == nil)
        #expect(CookingVoiceCommand.latest(in: "") == nil)
    }
}
