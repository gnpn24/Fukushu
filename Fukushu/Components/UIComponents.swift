import SwiftUI

struct TopLevelHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.largeTitle.weight(.bold))
            .foregroundStyle(Color.fukushuInk)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

struct SectionHeading: View {
    let title: String
    var subtitle: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(Color.fukushuInk)
            Spacer()
            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Color.fukushuSecondary)
            }
        }
    }
}

struct SourceBadge: View {
    let sourceType: SourceType

    var body: some View {
        Label(sourceType.title, systemImage: sourceType.icon)
            .font(.caption.weight(.semibold))
            .foregroundStyle(Color.fukushuAccent)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.fukushuAccentSoft, in: Capsule())
    }
}

struct StudyTagOption: Identifiable, Hashable {
    let name: String
    let color: StudyTagColor

    var id: String { name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current) }

    static func recent(items: [StudyItem], plans: [StudyPlan] = []) -> [StudyTagOption] {
        var seen = Set<String>()
        var result: [StudyTagOption] = []

        for item in items {
            guard let name = item.studyTagName?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !name.isEmpty else { continue }
            let key = normalized(name)
            guard seen.insert(key).inserted else { continue }
            result.append(StudyTagOption(name: name, color: item.studyTagColor))
        }

        for plan in plans where !plan.isArchived {
            let name = plan.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { continue }
            let key = normalized(name)
            guard seen.insert(key).inserted else { continue }
            result.append(StudyTagOption(name: name, color: .suggested(for: name)))
        }

        return result
    }

    private static func normalized(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }
}

struct StudyTagBadge: View {
    let name: String
    let color: StudyTagColor

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color.color)
                .frame(width: 6, height: 6)
            Text(name)
                .lineLimit(1)
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(color.color)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.color.opacity(0.11), in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("学習タグ、\(name)")
    }
}

struct StudyTagColorPicker: View {
    @Binding var selection: StudyTagColor

    var body: some View {
        HStack(spacing: 13) {
            ForEach(StudyTagColor.allCases) { option in
                Button {
                    selection = option
                } label: {
                    Circle()
                        .fill(option.color)
                        .frame(width: 28, height: 28)
                        .overlay {
                            if selection == option {
                                Image(systemName: "checkmark")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white)
                            }
                        }
                        .overlay {
                            Circle()
                                .stroke(option.color.opacity(selection == option ? 0.28 : 0), lineWidth: 5)
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(option.title)
                .accessibilityAddTraits(selection == option ? .isSelected : [])
            }
        }
    }
}

struct StudyTagInput: View {
    @Binding var name: String
    @Binding var color: StudyTagColor

    let options: [StudyTagOption]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !options.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(options) { option in
                            Button {
                                name = option.name
                                color = option.color
                            } label: {
                                StudyTagBadge(name: option.name, color: option.color)
                                    .overlay {
                                        if isSelected(option) {
                                            Capsule()
                                                .stroke(option.color.color.opacity(0.55), lineWidth: 1.5)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            HStack(spacing: 9) {
                Image(systemName: "tag.fill")
                    .foregroundStyle(name.trimmedForTag.isEmpty ? Color.fukushuSecondary : color.color)
                TextField("例：支援士、英語、学校", text: $name)
                    .textInputAutocapitalization(.never)
                if !name.isEmpty {
                    Button {
                        name = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Color.fukushuSecondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("学習タグを消去")
                }
            }
            .padding(.horizontal, 13)
            .frame(height: 48)
            .background(Color.fukushuBackground, in: RoundedRectangle(cornerRadius: 13, style: .continuous))

            if !name.trimmedForTag.isEmpty {
                StudyTagColorPicker(selection: $color)
            }
        }
    }

    private func isSelected(_ option: StudyTagOption) -> Bool {
        option.id == name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }
}

struct CompactStudyTagPicker: View {
    @Binding var name: String
    @Binding var color: StudyTagColor

    let options: [StudyTagOption]

    @State private var isEditing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if isEditing {
                StudyTagInput(name: $name, color: $color, options: options)

                Button("閉じる") {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        isEditing = false
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.fukushuAccent)
                .frame(maxWidth: .infinity, alignment: .trailing)
            } else if !trimmedName.isEmpty {
                HStack(spacing: 10) {
                    StudyTagBadge(name: trimmedName, color: color)
                    Spacer()
                    Button("変更") {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            isEditing = true
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.fukushuAccent)

                    Button {
                        name = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Color.fukushuSecondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("学習タグを外す")
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(options) { option in
                            Button {
                                name = option.name
                                color = option.color
                            } label: {
                                StudyTagBadge(name: option.name, color: option.color)
                            }
                            .buttonStyle(.plain)
                        }

                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                isEditing = true
                            }
                        } label: {
                            Label("新しいタグ", systemImage: "plus")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.fukushuAccent)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.fukushuAccentSoft, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct MetricCard: View {
    let title: String
    let value: String
    let icon: String
    var tint: Color = .fukushuAccent

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: icon)
                .font(.headline)
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(tint.opacity(0.12), in: Circle())

            Text(value)
                .font(.title3.weight(.bold))
                .foregroundStyle(Color.fukushuInk)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Text(title)
                .font(.caption)
                .foregroundStyle(Color.fukushuSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(padding: 16)
    }
}

struct StudyItemRow: View {
    let item: StudyItem
    var showsReviewDate = true
    var showsDisclosureIndicator = true

    private var itemTint: Color {
        item.studyTagName == nil ? Color.fukushuAccent : item.studyTagColor.color
    }

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: item.sourceType.icon)
                .font(.headline)
                .foregroundStyle(itemTint)
                .frame(width: 42, height: 42)
                .background(itemTint.opacity(0.11), in: RoundedRectangle(cornerRadius: 13, style: .continuous))

            VStack(alignment: .leading, spacing: 5) {
                Text(item.displayTitle)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.fukushuInk)
                    .lineLimit(1)

                if let preview = item.previewText {
                    Text(preview)
                        .font(.subheadline)
                        .foregroundStyle(Color.fukushuSecondary)
                        .lineLimit(1)
                } else {
                    Text(JapaneseDateText.short(item.studiedAt) + "に勉強")
                        .font(.subheadline)
                        .foregroundStyle(Color.fukushuSecondary)
                }

                if item.studyTagName != nil || (showsReviewDate && item.nextReviewAt != nil) {
                    HStack(spacing: 8) {
                        if let tagName = item.studyTagName {
                            StudyTagBadge(name: tagName, color: item.studyTagColor)
                        }

                        if showsReviewDate, let nextReviewAt = item.nextReviewAt {
                            Label(reviewDateText(nextReviewAt), systemImage: "arrow.clockwise")
                                .font(.caption)
                                .foregroundStyle(nextReviewAt <= .now ? Color.fukushuOrange : Color.fukushuSecondary)
                                .lineLimit(1)
                        }
                    }
                }
            }

            Spacer(minLength: 4)
            if showsDisclosureIndicator {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.secondary.opacity(0.45))
            }
        }
        .contentShape(Rectangle())
    }

    private func reviewDateText(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "今日が復習日" }
        if date < calendar.startOfDay(for: .now) { return "復習待ち" }
        return "次回 \(JapaneseDateText.short(date))"
    }
}

struct EmptyMessage: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(Color.fukushuAccent)
                .frame(width: 68, height: 68)
                .background(Color.fukushuAccentSoft, in: Circle())
            Text(title)
                .font(.headline)
                .foregroundStyle(Color.fukushuInk)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Color.fukushuSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }
}

struct FilledActionButtonStyle: ButtonStyle {
    var color: Color = .fukushuAccent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(color.opacity(configuration.isPressed ? 0.78 : 1), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct StudyContentView: View {
    let item: StudyItem
    var showOriginalText = true

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let word = item.word {
                contentBlock(title: "単語", text: word, icon: "character.book.closed")
            }
            if let meaning = item.meaning {
                contentBlock(title: "意味", text: meaning, icon: "text.bubble")
            }
            if let bookTitle = item.bookTitle {
                contentBlock(
                    title: "教材・参考書",
                    text: [bookTitle, item.pageDescription].compactMap { $0 }.joined(separator: "  "),
                    icon: "book.closed"
                )
            }
            if let memo = item.memo {
                contentBlock(title: "メモ", text: memo, icon: "note.text")
            }
            if let checkpoints = item.checkpoints {
                contentBlock(title: "確認ポイント", text: checkpoints, icon: "checkmark.bubble")
            }
            if showOriginalText, let originalText = item.originalText {
                contentBlock(title: "元のテキスト", text: originalText, icon: "doc.text")
            }
            if let sourceURL = item.sourceURL, let url = URL(string: sourceURL) {
                Link(destination: url) {
                    Label(sourceURL, systemImage: "safari")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.fukushuAccent)
                        .lineLimit(2)
                }
            }
            if let imageData = item.imageData, let image = UIImage(data: imageData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
    }

    private func contentBlock(title: String, text: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(title, systemImage: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.fukushuSecondary)
            Text(text)
                .font(.body)
                .foregroundStyle(Color.fukushuInk)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private extension String {
    var trimmedForTag: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
