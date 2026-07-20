import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct NewStudyItemView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \StudyItem.createdAt, order: .reverse) private var existingItems: [StudyItem]
    @Query(sort: \StudyPlan.createdAt, order: .reverse) private var studyPlans: [StudyPlan]
    @Query(sort: \StudyMaterial.lastUsedAt, order: .reverse) private var savedMaterials: [StudyMaterial]

    @State private var sourceType: SourceType = .quick
    @State private var title = ""
    @State private var memo = ""
    @State private var word = ""
    @State private var meaning = ""
    @State private var bookTitle = ""
    @State private var pageFrom = ""
    @State private var pageTo = ""
    @State private var sourceURL = ""
    @State private var originalText = ""
    @State private var checkpoints = ""
    @State private var studiedAt = Date.now
    @State private var durationMinutes = 0
    @State private var customDuration = ""
    @State private var showingDetails = false
    @State private var photoItem: PhotosPickerItem?
    @State private var imageData: Data?
    @State private var imageLoadError = false
    @State private var didParseAIText = false
    @State private var studyTagName = ""
    @State private var studyTagColor: StudyTagColor = .indigo
    @State private var saveBookForLater = true
    @State private var showingStudyTags = false
    @State private var showingAIMemoryImport = false

    private let durationOptions = [0, 5, 10, 15, 30, 60]

    init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-open-add-book") {
            _sourceType = State(initialValue: .book)
        }
        #endif
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.fukushuBackground.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 22) {
                        quickPromise
                        sourceTypePicker
                        mainInput
                        aiMemoryImportSection
                        studyTagInput
                        durationInput
                        optionalDetails
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 36)
                }
            }
            .navigationTitle("勉強を記録")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
            }
            .task(id: photoItem) {
                await loadPhoto()
            }
            .sheet(isPresented: $showingAIMemoryImport) {
                AIMemoryImportView(
                    context: aiMemoryContext,
                    studyTagName: cleanedStudyTagName,
                    studyTagColor: studyTagColor,
                    studiedAt: studiedAt,
                    durationMinutes: enteredDurationMinutes,
                    onSaved: { dismiss() }
                )
            }
        }
    }

    private var aiMemoryImportSection: some View {
        Button {
            showingAIMemoryImport = true
        } label: {
            HStack(spacing: 13) {
                Image(systemName: "wand.and.stars")
                    .font(.headline)
                    .foregroundStyle(Color.fukushuAccent)
                    .frame(width: 42, height: 42)
                    .background(Color.fukushuAccentSoft, in: Circle())

                VStack(alignment: .leading, spacing: 4) {
                    Text("AIで覚えたいことをまとめて追加")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.fukushuInk)
                        .multilineTextAlignment(.leading)
                    Text("プロンプトをコピー → 回答を貼るだけ")
                        .font(.caption)
                        .foregroundStyle(Color.fukushuSecondary)
                }

                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.fukushuSecondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .cardSurface()
    }

    private var studyTagInput: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showingStudyTags.toggle()
                }
            } label: {
                HStack {
                Label("学習タグ", systemImage: "tag.fill")
                    .font(.headline)
                    .foregroundStyle(Color.fukushuInk)
                    Spacer()
                    if let tagName = cleanedStudyTagName {
                        StudyTagBadge(name: tagName, color: studyTagColor)
                    } else {
                        Text("必要なときだけ")
                            .font(.caption)
                            .foregroundStyle(Color.fukushuSecondary)
                    }
                    Image(systemName: showingStudyTags ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.fukushuSecondary)
                }
            }
            .buttonStyle(.plain)

            if showingStudyTags {
                Divider().padding(.vertical, 12)
                CompactStudyTagPicker(
                    name: $studyTagName,
                    color: $studyTagColor,
                    options: Array(StudyTagOption.recent(items: existingItems, plans: studyPlans).prefix(6))
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .cardSurface()
    }

    private var quickPromise: some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles")
                .foregroundStyle(Color.fukushuAccent)
            Text("全部埋めなくて大丈夫。ひとつだけでも保存できます。")
                .font(.subheadline)
                .foregroundStyle(Color.fukushuSecondary)
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Color.fukushuAccentSoft, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var sourceTypePicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("どんな勉強？")
                .font(.headline)
                .foregroundStyle(Color.fukushuInk)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 9) {
                    ForEach(SourceType.registrationCases) { type in
                        Button {
                            withAnimation(.easeOut(duration: 0.18)) {
                                sourceType = type
                            }
                        } label: {
                            Label(type.title, systemImage: type.icon)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(sourceType == type ? .white : Color.fukushuInk)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 10)
                                .background(
                                    sourceType == type ? Color.fukushuAccent : Color.fukushuSurface,
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var mainInput: some View {
        VStack(alignment: .leading, spacing: 15) {
            switch sourceType {
            case .word:
                fieldLabel("単語", icon: "character.book.closed")
                styledField("例：acquire", text: $word)
                fieldLabel("意味", icon: "text.bubble")
                styledField("例：獲得する", text: $meaning)

            case .book:
                fieldLabel("教材・参考書名", icon: "book.closed")
                if !savedMaterials.isEmpty {
                    savedMaterialPicker
                }
                styledField("例：使っている参考書名", text: $bookTitle)
                HStack(spacing: 12) {
                    styledField("開始ページ", text: $pageFrom, keyboard: .numberPad)
                    styledField("終了ページ", text: $pageTo, keyboard: .numberPad)
                }
                materialSaveOption

            case .web:
                fieldLabel("ページ", icon: "link")
                styledField("URLを貼り付け", text: $sourceURL, keyboard: .URL)
                fieldLabel("タイトル（なくてもOK）", icon: "pencil.line")
                styledField("何について勉強した？", text: $title)

            case .photo:
                fieldLabel("写真", icon: "photo")
                photoPicker
                fieldLabel("タイトル（なくてもOK）", icon: "pencil.line")
                styledField("例：授業のノート", text: $title)

            case .timeOnly:
                fieldLabel("何を勉強した？（なくてもOK）", icon: "pencil.line")
                styledField("例：参考書を読む", text: $title)

            case .quick, .text:
                fieldLabel("何を勉強した？", icon: "pencil.line")
                styledField("例：今日覚えたこと", text: $title)
                fieldLabel("ひとことメモ（なくてもOK）", icon: "note.text")
                styledEditor("覚えておきたいことを、そのまま入力", text: $memo, minHeight: 105)
            }
        }
        .cardSurface()
    }

    private var durationInput: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                fieldLabel("勉強時間", icon: "clock")
                Spacer()
                Text("任意")
                    .font(.caption)
                    .foregroundStyle(Color.fukushuSecondary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 9) {
                    ForEach(durationOptions, id: \.self) { minutes in
                        Button {
                            durationMinutes = minutes
                            customDuration = ""
                        } label: {
                            Text(minutes == 0 ? "なし" : "\(minutes)分")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(durationMinutes == minutes && customDuration.isEmpty ? .white : Color.fukushuInk)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(
                                    durationMinutes == minutes && customDuration.isEmpty ? Color.fukushuMint : Color.fukushuBackground,
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack {
                TextField("自由入力", text: $customDuration)
                    .keyboardType(.numberPad)
                    .onChange(of: customDuration) { _, value in
                        if !value.isEmpty { durationMinutes = -1 }
                    }
                Text("分")
                    .foregroundStyle(Color.fukushuSecondary)
            }
            .padding(.horizontal, 14)
            .frame(height: 48)
            .background(Color.fukushuBackground, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        }
        .cardSurface()
    }

    private var optionalDetails: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showingDetails.toggle()
                }
            } label: {
                HStack {
                    Label("もう少し残す", systemImage: "slider.horizontal.3")
                        .font(.headline)
                        .foregroundStyle(Color.fukushuInk)
                    Spacer()
                    Text("任意")
                        .font(.caption)
                        .foregroundStyle(Color.fukushuSecondary)
                    Image(systemName: showingDetails ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.fukushuSecondary)
                }
            }
            .buttonStyle(.plain)

            if showingDetails {
                VStack(alignment: .leading, spacing: 15) {
                    Divider().padding(.vertical, 4)

                    if sourceType != .quick && sourceType != .text && sourceType != .timeOnly {
                        fieldLabel("メモ", icon: "note.text")
                        styledEditor("あとで思い出せる程度でOK", text: $memo, minHeight: 90)
                    }

                    fieldLabel("元のテキスト", icon: "doc.on.clipboard")
                    styledEditor("ChatGPTやGeminiの回答も、そのまま貼り付けられます", text: $originalText, minHeight: 130)

                    if AIReviewParser.parse(originalText) != nil {
                        Button {
                            applyParsedText()
                        } label: {
                            Label(didParseAIText ? "読み取りました" : "AI形式を読み取る", systemImage: didParseAIText ? "checkmark.circle.fill" : "wand.and.stars")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.fukushuAccent)
                        }
                    }

                    fieldLabel("確認ポイント", icon: "checkmark.bubble")
                    styledEditor("理解できているか確かめる質問など", text: $checkpoints, minHeight: 90)

                    fieldLabel("勉強した日", icon: "calendar")
                    DatePicker("勉強した日", selection: $studiedAt, in: ...Date.now, displayedComponents: .date)
                        .labelsHidden()
                        .tint(Color.fukushuAccent)
                }
                .padding(.top, 12)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .cardSurface()
    }

    private var photoPicker: some View {
        VStack(spacing: 12) {
            if let imageData, let image = UIImage(data: imageData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 260)
                    .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
            }

            PhotosPicker(selection: $photoItem, matching: .images) {
                Label(imageData == nil ? "写真を選ぶ" : "写真を選び直す", systemImage: "photo.on.rectangle.angled")
                    .font(.headline)
                    .foregroundStyle(Color.fukushuAccent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.fukushuAccentSoft, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            }

            if imageLoadError {
                Text("写真を読み込めませんでした。もう一度お試しください。")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }

    private var savedMaterialPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("保存した教材から選ぶ")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.fukushuSecondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(savedMaterials.prefix(8)) { material in
                        Button {
                            bookTitle = material.name
                        } label: {
                            Label(material.name, systemImage: "book.closed.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(
                                    isSelected(material) ? .white : Color.fukushuInk
                                )
                                .lineLimit(1)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(
                                    isSelected(material) ? Color.fukushuAccent : Color.fukushuBackground,
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var materialSaveOption: some View {
        Group {
            if matchingSavedMaterial != nil {
                Label("次回から選べる教材として保存済み", systemImage: "checkmark.square.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.fukushuMint)
            } else {
                Button {
                    saveBookForLater.toggle()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: saveBookForLater ? "checkmark.square.fill" : "square")
                            .foregroundStyle(saveBookForLater ? Color.fukushuAccent : Color.fukushuSecondary)
                        Text("次回から選べるように保存")
                            .font(.subheadline)
                            .foregroundStyle(Color.fukushuInk)
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func fieldLabel(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.fukushuInk)
    }

    private func styledField(
        _ placeholder: String,
        text: Binding<String>,
        keyboard: UIKeyboardType = .default
    ) -> some View {
        TextField(placeholder, text: text)
            .keyboardType(keyboard)
            .textInputAutocapitalization(keyboard == .URL ? .never : .sentences)
            .autocorrectionDisabled(keyboard == .URL)
            .padding(.horizontal, 14)
            .frame(height: 50)
            .background(Color.fukushuBackground, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    }

    private func styledEditor(_ placeholder: String, text: Binding<String>, minHeight: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            if text.wrappedValue.isEmpty {
                Text(placeholder)
                    .font(.body)
                    .foregroundStyle(Color.secondary.opacity(0.58))
                    .padding(.horizontal, 17)
                    .padding(.vertical, 16)
                    .allowsHitTesting(false)
            }
            TextEditor(text: text)
                .scrollContentBackground(.hidden)
                .padding(9)
                .frame(minHeight: minHeight)
        }
        .background(Color.fukushuBackground, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    }

    private var enteredDurationMinutes: Int {
        if !customDuration.isEmpty {
            return min(max(Int(customDuration) ?? 0, 0), 1_440)
        }
        return max(0, durationMinutes)
    }

    private var aiMemoryContext: String {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanTitle.isEmpty { return cleanTitle }

        let cleanWord = word.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanWord.isEmpty { return cleanWord }

        let cleanBook = bookTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanBook.isEmpty {
            let range = [pageFrom, pageTo]
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            if !range[0].isEmpty || !range[1].isEmpty {
                let pageText: String
                switch (range[0].isEmpty, range[1].isEmpty) {
                case (false, false): pageText = "P.\(range[0])〜\(range[1])"
                case (false, true): pageText = "P.\(range[0])"
                case (true, false): pageText = "〜P.\(range[1])"
                case (true, true): pageText = ""
                }
                return "\(cleanBook) \(pageText)"
            }
            return cleanBook
        }

        return "今回勉強した内容"
    }

    private var canSave: Bool {
        let hasText = [title, memo, word, meaning, bookTitle, sourceURL, originalText, checkpoints]
            .contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return hasText || imageData != nil || enteredDurationMinutes > 0
    }

    private func applyParsedText() {
        guard let parsed = AIReviewParser.parse(originalText) else { return }
        if let parsedTitle = parsed.title, title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            title = parsedTitle
        }
        if let parsedMemo = parsed.memo, memo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            memo = parsedMemo
        }
        if let parsedCheckpoints = parsed.checkpoints, checkpoints.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            checkpoints = parsedCheckpoints
        }
        didParseAIText = true
    }

    private func save() {
        guard canSave else { return }
        let minutes = enteredDurationMinutes
        let item = StudyItem(
            title: resolvedTitle,
            memo: memo,
            word: word,
            meaning: meaning,
            sourceType: sourceType,
            originalText: originalText,
            sourceURL: normalizedURL,
            imageData: imageData,
            bookTitle: bookTitle,
            pageFrom: Int(pageFrom),
            pageTo: Int(pageTo),
            checkpoints: checkpoints,
            studyTagName: cleanedStudyTagName,
            studyTagColor: studyTagColor,
            studiedAt: studiedAt,
            nextReviewAt: ReviewScheduler.firstReviewDate(after: studiedAt)
        )
        modelContext.insert(item)

        saveMaterialIfNeeded()

        if minutes > 0 {
            let seconds = minutes * 60
            let start = Calendar.current.date(byAdding: .second, value: -seconds, to: studiedAt) ?? studiedAt
            let session = StudySession(
                startedAt: start,
                endedAt: studiedAt,
                durationSeconds: seconds,
                studyItemID: item.id
            )
            modelContext.insert(session)
        }

        try? modelContext.save()
        dismiss()
    }

    private var cleanBookTitle: String {
        bookTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var matchingSavedMaterial: StudyMaterial? {
        guard !cleanBookTitle.isEmpty else { return nil }
        return savedMaterials.first {
            $0.name.compare(cleanBookTitle, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }
    }

    private func isSelected(_ material: StudyMaterial) -> Bool {
        material.name.compare(cleanBookTitle, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
    }

    private func saveMaterialIfNeeded() {
        guard sourceType == .book, !cleanBookTitle.isEmpty else { return }
        if let existing = matchingSavedMaterial {
            existing.lastUsedAt = .now
        } else if saveBookForLater {
            modelContext.insert(StudyMaterial(name: cleanBookTitle))
        }
    }

    private var cleanedStudyTagName: String? {
        let value = studyTagName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        return String(value.prefix(24))
    }

    private var resolvedTitle: String {
        let candidates = [
            title,
            word,
            bookTitle,
            URL(string: normalizedURL)?.host ?? "",
            firstMeaningfulLine(originalText),
            firstMeaningfulLine(memo)
        ]
        if let value = candidates.first(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
            return String(value.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
        }
        return sourceType == .timeOnly ? "勉強" : "勉強の記録"
    }

    private var normalizedURL: String {
        let trimmed = sourceURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if URL(string: trimmed)?.scheme != nil { return trimmed }
        return "https://" + trimmed
    }

    private func firstMeaningfulLine(_ text: String) -> String {
        text.components(separatedBy: .newlines)
            .first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } ?? ""
    }

    @MainActor
    private func loadPhoto() async {
        guard let photoItem else { return }
        do {
            guard let data = try await photoItem.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                imageLoadError = true
                return
            }
            imageData = compressedData(for: image)
            imageLoadError = false
        } catch {
            imageLoadError = true
        }
    }

    private func compressedData(for image: UIImage) -> Data? {
        let maxDimension: CGFloat = 2_000
        let longest = max(image.size.width, image.size.height)
        guard longest > maxDimension else {
            return image.jpegData(compressionQuality: 0.84) ?? image.pngData()
        }

        let scale = maxDimension / longest
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: size)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return resized.jpegData(compressionQuality: 0.84)
    }
}
