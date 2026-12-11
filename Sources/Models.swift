import SwiftUI

enum ReaderTheme: String, CaseIterable, Identifiable, Codable {
    case oledBlack = "OLED 真黑"
    case warmPaper = "温润纸感"
    case coolGray = "中性冷灰"

    var id: String { rawValue }

    var backgroundColor: Color {
        switch self {
        case .oledBlack: return Color.black
        case .warmPaper: return Color(red: 0.957, green: 0.945, blue: 0.918)
        case .coolGray: return Color(red: 0.910, green: 0.925, blue: 0.937)
        }
    }

    var textColor: Color {
        switch self {
        case .oledBlack: return Color(red: 0.68, green: 0.67, blue: 0.65)
        case .warmPaper: return Color(red: 0.173, green: 0.165, blue: 0.161)
        case .coolGray: return Color(red: 0.133, green: 0.145, blue: 0.165)
        }
    }

    var secondaryColor: Color {
        switch self {
        case .oledBlack: return Color(white: 0.45)
        case .warmPaper: return Color(red: 0.48, green: 0.45, blue: 0.42)
        case .coolGray: return Color(red: 0.40, green: 0.43, blue: 0.47)
        }
    }

    var colorScheme: ColorScheme {
        self == .oledBlack ? .dark : .light
    }
}

struct Chapter: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var paragraphs: [String]
}

struct HighlightItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var chapterIndex: Int
    var paragraphIndex: Int
    var text: String
    var explanation: String
    var usage: String
    var memoryHook: String
    var createdAt: Date = Date()
}

struct FlashcardItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var question: String
    var answer: String
    var memoryHook: String
    var mastered: Bool = false
}

struct Book: Identifiable, Codable {
    var id: UUID = UUID()
    var title: String
    var author: String
    var chapters: [Chapter]
    var currentChapterIndex: Int = 0
    var currentParagraphIndex: Int = 0
    var highlights: [HighlightItem] = []
    var flashcards: [FlashcardItem] = []
    var lastReadDate: Date = Date()
}

struct ReaderSettings: Codable {
    var theme: ReaderTheme = .oledBlack
    var fontSize: Double = 19.0
    var lineSpacing: Double = 10.0
    var speechRate: Float = 0.50
    var geminiApiKey: String = ""
}
