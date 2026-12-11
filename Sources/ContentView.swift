import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject var store: BookStore
    @State private var showImporter = false
    @State private var importError: String? = nil

    var body: some View {
        NavigationStack {
            List {
                Section("我的书架") {
                    ForEach(store.books) { book in
                        NavigationLink(destination: ReaderView(bookID: book.id)) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(book.title)
                                    .font(.headline)
                                    .lineLimit(1)
                                HStack {
                                    Text(book.author)
                                    Spacer()
                                    Text("第 \(book.currentChapterIndex + 1)/\(max(book.chapters.count, 1)) 章")
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .onDelete(perform: store.deleteBook)
                }
            }
            .navigationTitle("静阅 Studio")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showImporter = true
                    } label: {
                        Label("导入书籍", systemImage: "plus.circle.fill")
                    }
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.plainText, .pdf, UTType(filenameExtension: "md") ?? .plainText],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first {
                        do {
                            try store.importFile(from: url)
                        } catch {
                            importError = error.localizedDescription
                        }
                    }
                case .failure(let err):
                    importError = err.localizedDescription
                }
            }
            .alert("导入失败", isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })) {
                Button("好", role: .cancel) {}
            } message: {
                Text(importError ?? "")
            }
        }
        .preferredColorScheme(store.settings.theme.colorScheme)
    }
}

struct ReaderView: View {
    let bookID: UUID

    @EnvironmentObject var store: BookStore
    @StateObject private var speech = SpeechManager()
    @StateObject private var pomodoro = PomodoroManager()

    @State private var showChrome = true
    @State private var showOutlineSheet = false
    @State private var showSettingsSheet = false
    @State private var showFlashcardsSheet = false
    @State private var showPomodoroSheet = false
    @State private var isAnalyzing = false
    @State private var latestHighlight: HighlightItem? = nil

    private var book: Book? {
        store.books.first(where: { $0.id == bookID })
    }

    var body: some View {
        ZStack {
            store.settings.theme.backgroundColor.ignoresSafeArea()

            if let book = book, !book.chapters.isEmpty {
                let chapterIdx = min(book.currentChapterIndex, book.chapters.count - 1)
                let chapter = book.chapters[chapterIdx]

                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            Text(chapter.title)
                                .font(.title2.bold())
                                .foregroundStyle(store.settings.theme.textColor)
                                .padding(.top, 20)
                                .padding(.bottom, 8)

                            ForEach(Array(chapter.paragraphs.enumerated()), id: \.offset) { idx, para in
                                let isSpeakingThis = speech.activeParagraphIndex == idx
                                let isHighlighted = book.highlights.contains(where: { $0.chapterIndex == chapterIdx && $0.paragraphIndex == idx })

                                Text(para)
                                    .font(.system(size: store.settings.fontSize))
                                    .lineSpacing(store.settings.lineSpacing)
                                    .foregroundStyle(store.settings.theme.textColor)
                                    .padding(isSpeakingThis || isHighlighted ? 10 : 0)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(isSpeakingThis ? Color.accentColor.opacity(0.22) : (isHighlighted ? Color.yellow.opacity(0.16) : Color.clear))
                                    )
                                    .id(idx)
                                    .onTapGesture(count: 2) {
                                        analyzeParagraph(book: book, chapterIdx: chapterIdx, paraIdx: idx, text: para)
                                    }
                                    .onTapGesture {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            showChrome.toggle()
                                        }
                                    }
                                    .onAppear {
                                        store.updateProgress(bookID: book.id, chapterIndex: chapterIdx, paragraphIndex: idx)
                                    }
                            }

                            HStack {
                                if chapterIdx > 0 {
                                    Button("上一章") {
                                        store.updateProgress(bookID: book.id, chapterIndex: chapterIdx - 1, paragraphIndex: 0)
                                    }
                                    .buttonStyle(.bordered)
                                }
                                Spacer()
                                if chapterIdx + 1 < book.chapters.count {
                                    Button("下一章") {
                                        store.updateProgress(bookID: book.id, chapterIndex: chapterIdx + 1, paragraphIndex: 0)
                                    }
                                    .buttonStyle(.borderedProminent)
                                }
                            }
                            .padding(.top, 28)
                            .padding(.bottom, 100)
                        }
                        .padding(.horizontal, 22)
                    }
                    .onChange(of: speech.activeParagraphIndex) { _, newIdx in
                        if let target = newIdx {
                            withAnimation {
                                proxy.scrollTo(target, anchor: .center)
                            }
                        }
                    }
                }
                .overlay(alignment: .leading) {
                    // 屏幕左边缘上下滑动无级调亮度（专为单手握持优化）
                    Color.clear
                        .frame(width: 24)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 8)
                                .onChanged { value in
                                    let delta = -value.translation.height / 1800.0
                                    let current = UIScreen.main.brightness
                                    UIScreen.main.brightness = min(1.0, max(0.05, current + delta))
                                }
                        )
                }

                if showChrome {
                    VStack {
                        Spacer()
                        bottomToolbar(book: book, chapter: chapter)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }

            if isAnalyzing {
                ProgressView("AI 精读拆解中...")
                    .padding(20)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(showChrome ? .visible : .hidden, for: .navigationBar)
        .onDisappear {
            speech.stop()
        }
        .sheet(isPresented: $showOutlineSheet) {
            if let book = book {
                OutlineSheetView(book: book) { selectedIdx in
                    store.updateProgress(bookID: book.id, chapterIndex: selectedIdx, paragraphIndex: 0)
                    showOutlineSheet = false
                }
                .presentationDetents([.medium, .large])
            }
        }
        .sheet(isPresented: $showSettingsSheet) {
            SettingsSheetView()
                .presentationDetents([.medium])
        }
        .sheet(isPresented: $showPomodoroSheet) {
            PomodoroSheetView(pomodoro: pomodoro)
                .presentationDetents([.fraction(0.42)])
        }
        .sheet(isPresented: $showFlashcardsSheet) {
            if let book = book {
                FlashcardDeckView(book: book)
                    .presentationDetents([.large])
            }
        }
        .sheet(item: $latestHighlight) { item in
            VStack(alignment: .leading, spacing: 14) {
                Text("AI 深度精读卡片").font(.headline)
                Text("「\(item.text)」").font(.subheadline).foregroundStyle(.secondary).lineLimit(3)
                Divider()
                Label(item.explanation, systemImage: "lightbulb.fill")
                Label(item.usage, systemImage: "hammer.fill")
                Label(item.memoryHook, systemImage: "brain.head.profile")
                Spacer()
                Text("已自动同步至本书「记忆闪卡」").font(.caption).foregroundStyle(.secondary)
            }
            .padding(22)
            .presentationDetents([.medium])
        }
    }

    private func bottomToolbar(book: Book, chapter: Chapter) -> some View {
        VStack(spacing: 10) {
            if speech.isSpeaking {
                HStack(spacing: 24) {
                    Button { speech.skipPrevious() } label: { Image(systemName: "backward.fill") }
                    Button { speech.togglePlayPause() } label: {
                        Image(systemName: speech.isPaused ? "play.circle.fill" : "pause.circle.fill")
                            .font(.title2)
                    }
                    Button { speech.skipNext() } label: { Image(systemName: "forward.fill") }
                    Button { speech.stop() } label: { Image(systemName: "xmark.circle") }
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 20)
                .background(.ultraThinMaterial, in: Capsule())
            }

            HStack {
                toolButton(icon: "list.bullet", title: "大纲") { showOutlineSheet = true }
                Spacer()
                toolButton(icon: speech.isSpeaking ? "waveform" : "headphones", title: "听书") {
                    if speech.isSpeaking {
                        speech.togglePlayPause()
                    } else {
                        speech.start(bookTitle: book.title, paragraphs: chapter.paragraphs, startIndex: book.currentParagraphIndex, rate: store.settings.speechRate)
                    }
                }
                Spacer()
                toolButton(icon: "rectangle.stack.fill", title: "闪卡") { showFlashcardsSheet = true }
                Spacer()
                toolButton(icon: "timer", title: pomodoro.isRunning ? pomodoro.formattedTime : "番茄钟") { showPomodoroSheet = true }
                Spacer()
                toolButton(icon: "textformat.size", title: "排版") { showSettingsSheet = true }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22))
            .padding(.horizontal, 14)
            .padding(.bottom, 6)
        }
    }

    private func toolButton(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 18))
                Text(title).font(.caption2)
            }
            .frame(minWidth: 44)
        }
        .foregroundStyle(.primary)
    }

    private func analyzeParagraph(book: Book, chapterIdx: Int, paraIdx: Int, text: String) {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        isAnalyzing = true
        Task {
            let result = await AIService.analyze(paragraph: text, apiKey: store.settings.geminiApiKey)
            let item = HighlightItem(
                chapterIndex: chapterIdx,
                paragraphIndex: paraIdx,
                text: text,
                explanation: result.explanation,
                usage: result.usage,
                memoryHook: result.memoryHook
            )
            store.addHighlight(bookID: book.id, item: item)
            isAnalyzing = false
            latestHighlight = item
        }
    }
}

struct OutlineSheetView: View {
    let book: Book
    let onSelect: (Int) -> Void

    var body: some View {
        NavigationStack {
            List(Array(book.chapters.enumerated()), id: \.offset) { idx, chapter in
                Button {
                    onSelect(idx)
                } label: {
                    HStack {
                        Text(chapter.title)
                            .foregroundStyle(idx == book.currentChapterIndex ? Color.accentColor : .primary)
                        Spacer()
                        if idx == book.currentChapterIndex {
                            Image(systemName: "bookmark.fill").foregroundStyle(Color.accentColor)
                        }
                    }
                }
            }
            .navigationTitle("目录大纲")
        }
    }
}

struct SettingsSheetView: View {
    @EnvironmentObject var store: BookStore

    var body: some View {
        NavigationStack {
            Form {
                Section("护眼主题") {
                    Picker("主题", selection: $store.settings.theme) {
                        ForEach(ReaderTheme.allCases) { theme in
                            Text(theme.rawValue).tag(theme)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("排版与语速") {
                    HStack {
                        Text("字号 \(Int(store.settings.fontSize))")
                        Slider(value: $store.settings.fontSize, in: 14...30, step: 1)
                    }
                    HStack {
                        Text("行距 \(Int(store.settings.lineSpacing))")
                        Slider(value: $store.settings.lineSpacing, in: 4...22, step: 1)
                    }
                    HStack {
                        Text("语速")
                        Slider(value: $store.settings.speechRate, in: 0.35...0.65, step: 0.02)
                    }
                }

                Section("AI 深度精读（可选）") {
                    SecureField("粘贴 Gemini API Key", text: $store.settings.geminiApiKey)
                }
            }
            .navigationTitle("阅读设置")
            .onDisappear { store.save() }
        }
    }
}

struct PomodoroSheetView: View {
    @ObservedObject var pomodoro: PomodoroManager

    var body: some View {
        VStack(spacing: 20) {
            Text(pomodoro.isBreakMode ? "护眼休息中 (20-20-20)" : "沉浸阅读专注")
                .font(.headline)
            Text(pomodoro.formattedTime)
                .font(.system(size: 56, weight: .bold, design: .monospaced))
            HStack(spacing: 16) {
                Button(pomodoro.isRunning ? "暂停" : "开始") {
                    pomodoro.toggle()
                }
                .buttonStyle(.borderedProminent)

                Button("25分钟") { pomodoro.reset(minutes: 25, breakMode: false) }
                    .buttonStyle(.bordered)

                Button("5分钟休息") { pomodoro.reset(minutes: 5, breakMode: true) }
                    .buttonStyle(.bordered)
            }
        }
        .padding()
    }
}

struct FlashcardDeckView: View {
    @EnvironmentObject var store: BookStore
    let book: Book
    @State private var currentIndex = 0
    @State private var showAnswer = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                if book.flashcards.isEmpty {
                    ContentUnavailableView("暂无记忆闪卡", systemImage: "rectangle.stack", description: Text("在阅读页面双击任意段落，即可自动生成精读闪卡"))
                } else {
                    let safeIdx = min(currentIndex, book.flashcards.count - 1)
                    let card = book.flashcards[safeIdx]

                    Text("\(safeIdx + 1) / \(book.flashcards.count)")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 16) {
                        Text(card.question)
                            .font(.title3.bold())
                        if showAnswer {
                            Divider()
                            Text(card.answer).font(.body)
                            Text("🧠 记忆联想：\(card.memoryHook)")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        } else {
                            Spacer()
                            Text("轻点卡片查看解析与记忆联想")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                        }
                        Spacer()
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, minHeight: 340)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
                    .padding(.horizontal)
                    .onTapGesture {
                        withAnimation { showAnswer.toggle() }
                    }

                    HStack(spacing: 28) {
                        Button("忘了，稍后再看") {
                            store.toggleFlashcardMastered(bookID: book.id, cardID: card.id, mastered: false)
                            nextCard()
                        }
                        .buttonStyle(.bordered)

                        Button("已记住") {
                            store.toggleFlashcardMastered(bookID: book.id, cardID: card.id, mastered: true)
                            nextCard()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
            }
            .navigationTitle("记忆闪卡")
        }
    }

    private func nextCard() {
        showAnswer = false
        if currentIndex + 1 < book.flashcards.count {
            currentIndex += 1
        } else {
            currentIndex = 0
        }
    }
}
