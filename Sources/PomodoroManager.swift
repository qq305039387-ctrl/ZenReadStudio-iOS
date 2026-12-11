import SwiftUI
import UIKit

@MainActor
class PomodoroManager: ObservableObject {
    @Published var secondsRemaining: Int = 25 * 60
    @Published var isRunning: Bool = false
    @Published var isBreakMode: Bool = false

    private var timer: Timer?

    var formattedTime: String {
        let m = secondsRemaining / 60
        let s = secondsRemaining % 60
        return String(format: "%02d:%02d", m, s)
    }

    func toggle() {
        if isRunning { pause() } else { start() }
    }

    func start() {
        isRunning = true
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self = self else { return }
                if self.secondsRemaining > 0 {
                    self.secondsRemaining -= 1
                } else {
                    self.finishCycle()
                }
            }
        }
    }

    func pause() {
        isRunning = false
        timer?.invalidate()
    }

    func reset(minutes: Int, breakMode: Bool = false) {
        pause()
        isBreakMode = breakMode
        secondsRemaining = minutes * 60
    }

    private func finishCycle() {
        pause()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        isBreakMode.toggle()
        secondsRemaining = isBreakMode ? 5 * 60 : 25 * 60
    }
}
