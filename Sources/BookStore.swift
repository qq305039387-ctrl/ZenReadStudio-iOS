import Foundation
import PDFKit
import SwiftUI

@MainActor
class BookStore: ObservableObject {
    @Published var books: [Book] = []
    @Published var settings: ReaderSettings = ReaderSettings()

    private let booksURL: URL
    private let settingsURL: URL

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        self.booksURL = docs.appendingPathComponent("zenread_books.json")
        self.settingsURL = docs.appendingPathComponent("zenread_settings.json")
        load()
        if books.isEmpty {
            books = [BookStore.sampleBook()]
            save()
        }
    }

    func save() {
        if let data = try? JSONEncoder().encode(books) {
            try? data.write(to: booksURL, options: .atomic)
        }
        if let sData = try? JSONEncoder().encode(settings) {
            try? sData.write(to: settingsURL, options: .atomic)
        }
    }

    func load() {
        if let data = try? Data(contentsOf: booksURL),
           let decoded = try? JSONDecoder().decode([Book].self, from: data) {
            self.books = decoded
        }
        if let sData = try? Data(contentsOf: settingsURL),
           let decoded = try? JSONDecoder().decode(ReaderSettings.self, from: sData) {
            self.settings = decoded
        }
    }

    func updateProgress(bookID: UUID, chapterIndex: Int, paragraphIndex: Int) {
        guard let idx = books.firstIndex(where: { $0.id == bookID }) else { return }
        books[idx].currentChapterIndex = chapterIndex
        books[idx].currentParagraphIndex = paragraphIndex
        books[idx].lastReadDate = Date()
        save()
    }

    func addHighlight(bookID: UUID, item: HighlightItem) {
        guard let idx = books.firstIndex(where: { $0.id == bookID }) else { return }
        books[idx].highlights.insert(item, at: 0)
        let card = FlashcardItem(
            question: "如何理解并运用：\n「\(String(item.text.prefix(42)))...」？",
            answer: "\(item.explanation)\n\n【具体用法】\(item.usage)",
            memoryHook: item.memoryHook
        )
        books[idx].flashcards.insert(card, at: 0)
        save()
    }

    func toggleFlashcardMastered(bookID: UUID, cardID: UUID, mastered: Bool) {
        guard let bIdx = books.firstIndex(where: { $0.id == bookID }),
              let cIdx = books[bIdx].flashcards.firstIndex(where: { $0.id == cardID }) else { return }
        books[bIdx].flashcards[cIdx].mastered = mastered
        save()
    }

    func deleteBook(at offsets: IndexSet) {
        books.remove(atOffsets: offsets)
        save()
    }

    func importFile(from url: URL) throws {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        let ext = url.pathExtension.lowercased()
        let title = url.deletingPathExtension().lastPathComponent
        var fullText = ""

        if ext == "pdf" {
            if let pdf = PDFDocument(url: url) {
                for i in 0..<pdf.pageCount {
                    if let pageText = pdf.page(at: i)?.string {
                        fullText += pageText + "\n\n"
                    }
                }
            }
        } else {
            if let str = try? String(contentsOf: url, encoding: .utf8) {
                fullText = str
            } else if let data = try? Data(contentsOf: url),
                      let gbk = String(data: data, encoding: String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))) {
                fullText = gbk
            }
        }

        let chapters = parseChapters(from: fullText, fallbackTitle: title)
        let newBook = Book(title: title, author: "本地导入", chapters: chapters)
        books.insert(newBook, at: 0)
        save()
    }

    private func parseChapters(from text: String, fallbackTitle: String) -> [Chapter] {
        let lines = text.components(separatedBy: .newlines)
        let pattern = #"^(第[零一二三四五六七八九十百千万0-9]+[章回节卷部].*|Chapter\s+\d+.*|#+\s+.+)$"#
        let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])

        var chapters: [Chapter] = []
        var currentTitle = "正文"
        var currentParagraphs: [String] = []

        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { continue }

            let range = NSRange(location: 0, length: line.utf16.count)
            if let match = regex?.firstMatch(in: line, options: [], range: range), match.range.location != NSNotFound {
                if !currentParagraphs.isEmpty {
                    chapters.append(Chapter(title: currentTitle, paragraphs: currentParagraphs))
                }
                currentTitle = line.replacingOccurrences(of: "#", with: "").trimmingCharacters(in: .whitespaces)
                currentParagraphs = []
            } else {
                currentParagraphs.append(line)
            }
        }

        if !currentParagraphs.isEmpty {
            chapters.append(Chapter(title: currentTitle, paragraphs: currentParagraphs))
        }

        if chapters.isEmpty {
            chapters.append(Chapter(title: fallbackTitle, paragraphs: ["未能提取到有效文本内容。"]))
        }
        return chapters
    }

    static func sampleBook() -> Book {
        Book(
            title: "深度阅读与认知升级（示例）",
            author: "静阅 Studio 内置",
            chapters: [
                Chapter(
                    title: "第一章 为什么大屏与手机需要不同的阅读方式",
                    paragraphs: [
                        "在 iPhone 15 Pro Max 的 6.7 寸 OLED 屏幕上，真正的沉浸感来自零干扰的排版与符合直觉的单手操作。",
                        "当你把屏幕左边缘当作隐形亮度滑块，把底部留给大拇指自然触及的工具栏，阅读就会从“操作软件”回归到“与作者对话”。",
                        "夜间使用纯黑背景配合柔和暖灰文字，不仅能发挥 OLED 像素自发光的省电优势，还能彻底消除暗室下的背光刺眼感。"
                    ]
                ),
                Chapter(
                    title: "第二章 从“看过”到“记住并会用”的闭环",
                    paragraphs: [
                        "大多数人读完一本书一周后就忘掉 80% 的内容，原因在于只有被动输入，缺少主动提取与场景联想。",
                        "双击任意段落，即可触发 AI 重点解析，把抽象观点拆解为大白话解释、具体用法和记忆钩子，并自动沉淀为复习闪卡。",
                        "在通勤或排队时打开闪卡流，右滑记住、左滑重温，碎片时间也能完成高质量的长期记忆巩固。"
                    ]
                )
            ],
            flashcards: [
                FlashcardItem(
                    question: "如何打破“看书就忘”的魔咒？",
                    answer: "建立输入到输出的闭环：将核心观点转化为大白话解释 + 具体实操场景，并通过主动回忆闪卡定期提取。",
                    memoryHook: "把大脑想象成肌肉：光看别人举铁（被动阅读）不长肌肉，自己拉起重量（主动回忆）才有效。"
                )
            ]
        )
    }
}
