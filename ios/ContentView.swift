// The Cost — Native iPhone SwiftUI Interface (v1.4.0)

import SwiftUI
import UIKit

struct ContentView: View {
    @ObservedObject var engine: GameEngine

    var body: some View {
        ZStack {
            AppPalette.night.ignoresSafeArea()

            VStack(spacing: 8) {
                headerBar
                statsRow
                nutritionStrip
                sceneBlock
                choicesSection
                bottomLogBar
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)

            if let echo = engine.activeEcho {
                echoOverlay(echo)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .animation(.easeInOut(duration: 0.18), value: engine.selectedChoiceID)
        .animation(.easeInOut(duration: 0.2), value: engine.activeEcho != nil)
        .animation(.easeInOut(duration: 0.2), value: engine.lastDeltaText)
        .sheet(item: $engine.activeTooltip) { tip in
            TooltipSheet(context: tip)
                .presentationDetents([.height(270)])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $engine.showHistory) {
            HistorySheet(engine: engine)
        }
        .sheet(isPresented: $engine.showGallery) {
            EndingsGallerySheet(engine: engine)
        }
        .sheet(isPresented: $engine.showEnding) {
            EndingSheet(engine: engine)
                .interactiveDismissDisabled(engine.state.isGameOver)
        }
        .alert(item: $engine.availableUpdate) { info in
            Alert(
                title: Text("Доступно обновление v\(info.version)"),
                message: Text(info.changelog),
                primaryButton: .default(Text("Скачать")) {
                    if let url = URL(string: info.downloadURL) {
                        UIApplication.shared.open(url)
                    }
                },
                secondaryButton: .cancel(Text("Позже"))
            )
        }
    }

    // MARK: - Top Header

    private var headerBar: some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(AppConstants.appName)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(AppPalette.amber)
                    Text("v\(AppConstants.version)")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(AppPalette.steelLight)
                }
                Text("Возраст: \(engine.state.age) лет · Неделя \(engine.state.week) · \(engine.state.stage.title)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(AppPalette.softWhite)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button {
                engine.showHistory = true
            } label: {
                Label("Лог", systemImage: "clock.arrow.circlepath")
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(AppPalette.slate)
                    .foregroundColor(AppPalette.softWhite)
                    .cornerRadius(6)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(AppPalette.steelDark, lineWidth: 1))
            }

            Menu {
                Section("Темп жизни") {
                    ForEach(PaceMode.allCases) { mode in
                        Button {
                            engine.setPaceMode(mode)
                        } label: {
                            HStack {
                                Text(mode.title)
                                if engine.state.paceMode == mode {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                }
                Section {
                    Button {
                        engine.showGallery = true
                    } label: {
                        Label("Концовки (\(engine.unlockedEndings.count)/\(engine.endingsOrdered.count))", systemImage: "trophy")
                    }
                    Button(role: .destructive) {
                        engine.startNewGame(preservePace: true)
                    } label: {
                        Label("Новая жизнь", systemImage: "arrow.counterclockwise")
                    }
                }
            } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 34, height: 30)
                    .background(AppPalette.slate)
                    .foregroundColor(AppPalette.amber)
                    .cornerRadius(6)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(AppPalette.steelDark, lineWidth: 1))
            }
        }
    }

    // MARK: - 5 Clickable Stats

    private var statsRow: some View {
        HStack(spacing: 4) {
            ForEach(StatKey.allCases) { key in
                let val = engine.state.statValue(key)
                Button {
                    engine.openStatTooltip(key)
                } label: {
                    VStack(spacing: 3) {
                        HStack(spacing: 3) {
                            Image(systemName: key.symbolName)
                                .font(.system(size: 10))
                                .foregroundColor(key.color)
                            Text("\(val)")
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundColor(val < 30 ? AppPalette.red : AppPalette.softWhite)
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(AppPalette.night)
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(val < 30 ? AppPalette.red : key.color)
                                    .frame(width: geo.size.width * CGFloat(min(max(val, 0), 100)) / 100.0)
                            }
                        }
                        .frame(height: 5)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 5)
                    .frame(maxWidth: .infinity)
                    .background(AppPalette.slate)
                    .cornerRadius(6)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(val < 30 ? AppPalette.red.opacity(0.8) : AppPalette.steelDark, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Clickable Nutrition & Body Metrics Strip

    private var nutritionStrip: some View {
        let nut = engine.state.nutrition
        let qColor: Color = nut.nutritionQuality > 70.0
            ? AppPalette.green
            : (nut.nutritionQuality < 35.0 ? AppPalette.red : AppPalette.softWhite)

        return Button {
            engine.openNutritionTooltip()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "fork.knife")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(AppPalette.green)
                Text(nut.summaryLine)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(qColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 2)
                Image(systemName: "info.circle")
                    .font(.system(size: 11))
                    .foregroundColor(AppPalette.steelLight)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .background(AppPalette.slate.opacity(0.92))
            .cornerRadius(6)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(AppPalette.steelDark, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Flat-Vector Scene Banner + Floating Delta & Stage Toasts

    private var sceneBlock: some View {
        ZStack(alignment: .topTrailing) {
            SceneRenderer(
                stage: engine.state.stage,
                age: engine.state.age,
                heightCm: engine.state.nutrition.heightCm,
                bmi: engine.state.nutrition.bmi,
                health: engine.state.statValue(.health),
                mind: engine.state.statValue(.mind)
            )
            .frame(height: 126)

            VStack(alignment: .trailing, spacing: 4) {
                if let stageMsg = engine.stageBannerText {
                    Text(stageMsg)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(AppPalette.amber)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(AppPalette.night.opacity(0.92))
                        .cornerRadius(5)
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(AppPalette.amber, lineWidth: 1))
                }
                if let deltaMsg = engine.lastDeltaText {
                    Text(deltaMsg)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(AppPalette.softYellow)
                        .multilineTextAlignment(.trailing)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(AppPalette.night.opacity(0.88))
                        .cornerRadius(5)
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(AppPalette.cyan.opacity(0.8), lineWidth: 1))
                }
            }
            .padding(6)
        }
    }

    // MARK: - 2 Large Weekly Choices Separated by "ИЛИ"

    private var choicesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Дилемма недели: выбери 1 из 2 шагов")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(AppPalette.amber)
                Spacer()
                Text(engine.state.paceMode.shortLabel)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(AppPalette.steelLight)
            }

            if engine.currentChoices.count >= 2 {
                let leftChoice = engine.currentChoices[0]
                let rightChoice = engine.currentChoices[1]

                VStack(spacing: 10) {
                    ChoiceCardView(
                        choice: leftChoice,
                        slotIndex: 0,
                        isSelected: engine.selectedChoiceID == leftChoice.id,
                        isDimmed: engine.selectedChoiceID != nil && engine.selectedChoiceID != leftChoice.id
                    ) {
                        engine.selectChoice(leftChoice)
                    }

                    HStack(spacing: 10) {
                        Rectangle().fill(AppPalette.steelDark).frame(height: 1)
                        Text("ИЛИ")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(AppPalette.amber)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3)
                            .background(AppPalette.slate)
                            .cornerRadius(10)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(AppPalette.amber, lineWidth: 1))
                        Rectangle().fill(AppPalette.steelDark).frame(height: 1)
                    }

                    ChoiceCardView(
                        choice: rightChoice,
                        slotIndex: 1,
                        isSelected: engine.selectedChoiceID == rightChoice.id,
                        isDimmed: engine.selectedChoiceID != nil && engine.selectedChoiceID != rightChoice.id
                    ) {
                        engine.selectChoice(rightChoice)
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
        .frame(maxHeight: .infinity)
    }

    // MARK: - Bottom Last-Log Strip

    private var bottomLogBar: some View {
        let lastEntry = engine.state.history.last
        let lineText: String = {
            guard let entry = lastEntry else {
                return "Лог: Начало пути — сделай первый выбор."
            }
            return "Последнее [\(entry.age) л., Н.\(entry.week)]: \(entry.title)"
        }()

        return HStack(spacing: 8) {
            Text(lineText)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(AppPalette.steelLight)
                .lineLimit(1)
            Spacer(minLength: 4)
            Button("Открыть лог") {
                engine.showHistory = true
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(AppPalette.cyan)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(AppPalette.slate.opacity(0.9))
        .cornerRadius(7)
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(AppPalette.steelDark, lineWidth: 1))
    }

    // MARK: - Delayed Echo Card Overlay

    private func echoOverlay(_ echo: EchoAlert) -> some View {
        ZStack {
            AppPalette.night.opacity(0.75)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "waveform.path.ecg")
                        .foregroundColor(AppPalette.red)
                    Text("Эхо прошлого")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(AppPalette.red)
                }
                Text(echo.title)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(AppPalette.amber)
                Text(echo.body)
                    .font(.system(size: 14))
                    .foregroundColor(AppPalette.softWhite)
                if !echo.deltasLine.isEmpty {
                    Text(echo.deltasLine)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundColor(AppPalette.cyan)
                }
                Button("Дальше") {
                    engine.dismissEcho()
                }
                .font(.system(size: 14, weight: .bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(AppPalette.amber)
                .foregroundColor(AppPalette.night)
                .cornerRadius(8)
            }
            .padding(16)
            .background(Color(hex: 0x3E2731))
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppPalette.red, lineWidth: 2))
            .padding(.horizontal, 20)
        }
    }
}

// MARK: - Large Dilemma Choice Card

private struct ChoiceCardView: View {
    let choice: WeekChoice
    let slotIndex: Int
    let isSelected: Bool
    let isDimmed: Bool
    let action: () -> Void

    private var borderColor: Color {
        if isSelected { return AppPalette.softYellow }
        if choice.fatalChance > 0.0 { return AppPalette.red }
        if choice.hasEcho || choice.isHeavy { return AppPalette.amber }
        if choice.isFood { return AppPalette.green }
        return AppPalette.steelDark
    }

    private var contextLine: String {
        let note = choice.logNote.trimmingCharacters(in: .whitespacesAndNewlines)
        if !note.isEmpty && note != choice.title.trimmingCharacters(in: .whitespacesAndNewlines) {
            return note
        }
        if choice.isFood { return "Влияет на рацион, рост и самочувствие." }
        if choice.category == "risk" { return "Высокая ставка с необратимым исходом." }
        if choice.category == "study" { return "Вложение сил в будущие возможности." }
        if choice.category == "work" { return "Шаг в карьере и графике жизни." }
        if choice.category == "family" || choice.category == "social" || choice.category == "bonds" {
            return "Решение о доверии и людях рядом."
        }
        return "Влияет на запас сил и ход недели."
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Image(systemName: choice.categorySymbol)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(choice.isFood ? AppPalette.green : (choice.category == "risk" ? AppPalette.red : AppPalette.cyan))
                    Text(choice.categoryLabel)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(choice.isFood ? AppPalette.green : (choice.category == "risk" ? AppPalette.red : AppPalette.cyan))
                    Spacer()
                    Text("[\(slotIndex + 1)]")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(AppPalette.amber)
                }

                Text(choice.title)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(AppPalette.softWhite)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(contextLine)
                    .font(.system(size: 12))
                    .foregroundColor(AppPalette.steelLight)
                    .lineLimit(2)

                Spacer(minLength: 2)

                if !choice.proText.isEmpty {
                    Text("Плюс: \(choice.proText)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(AppPalette.green)
                }
                if !choice.conText.isEmpty {
                    Text("Цена: \(choice.conText)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(choice.isHeavy ? AppPalette.amber : AppPalette.red)
                }

                HStack(spacing: 5) {
                    ForEach(choice.affectedStatKeys) { sk in
                        Image(systemName: sk.symbolName)
                            .font(.system(size: 11))
                            .foregroundColor(sk.color)
                    }
                    if choice.isFood {
                        ForEach(choice.foodTags, id: \.self) { tag in
                            badge(tag, color: AppPalette.green)
                        }
                    }
                    if choice.hasEcho {
                        badge("Может оставить Эхо", color: AppPalette.amber)
                    }
                    Spacer()
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(isSelected ? AppPalette.steelDark : (choice.isFood ? AppPalette.foodTint : AppPalette.slate))
            .cornerRadius(10)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(borderColor, lineWidth: isSelected ? 2.5 : 1.5))
            .opacity(isDimmed ? 0.16 : 1.0)
        }
        .buttonStyle(.plain)
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(color)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(AppPalette.night.opacity(0.9))
            .cornerRadius(4)
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(color, lineWidth: 1))
    }
}

// MARK: - Stat & Nutrition Tooltip Sheet

private struct TooltipSheet: View {
    @Environment(\.dismiss) private var dismiss
    let context: TooltipContext

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: context.iconSystemName)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(AppPalette.cyan)
                Text(context.title)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(AppPalette.amber)
                Spacer()
                Text(context.valueText)
                    .font(.system(size: 17, weight: .bold, design: .monospaced))
                    .foregroundColor(Color(hex: context.valueColorHex))
            }

            Text(context.subtitle)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(AppPalette.steelLight)

            Text(context.descriptionText)
                .font(.system(size: 14))
                .foregroundColor(AppPalette.softWhite)

            Text(context.effectText)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(AppPalette.skinLight)

            Spacer()

            Button("Закрыть") {
                dismiss()
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(AppPalette.steelDark)
            .foregroundColor(AppPalette.softWhite)
            .cornerRadius(8)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppPalette.slate)
    }
}

// MARK: - History Sheet

private struct HistorySheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var engine: GameEngine

    @State private var filter: HistoryFilter = .all
    @State private var selectedStage: LifeStage = .infant
    @State private var newestFirst: Bool = true

    private var filteredEntries: [DecisionLogEntry] {
        let base = engine.state.history.filter { entry in
            switch filter {
            case .all:
                return true
            case .food:
                return entry.category == "food"
            case .heavy:
                return entry.isHeavy || entry.isEcho || !entry.setFlags.isEmpty
            case .stage:
                return entry.stage == selectedStage
            }
        }
        return newestFirst ? base.reversed() : base
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    ForEach(HistoryFilter.allCases) { f in
                        Button(f.title) {
                            filter = f
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(filter == f ? AppPalette.amber : AppPalette.slate)
                        .foregroundColor(filter == f ? AppPalette.night : AppPalette.softWhite)
                        .cornerRadius(6)
                    }
                    Spacer()
                    Button {
                        newestFirst.toggle()
                    } label: {
                        Image(systemName: newestFirst ? "arrow.down" : "arrow.up")
                            .font(.system(size: 12, weight: .bold))
                            .frame(width: 28, height: 28)
                            .background(AppPalette.slate)
                            .foregroundColor(AppPalette.cyan)
                            .cornerRadius(6)
                    }
                }
                .padding(.horizontal, 12)

                if filter == .stage {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(LifeStage.allCases) { st in
                                Button(st.title) {
                                    selectedStage = st
                                }
                                .font(.system(size: 11, weight: .semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(selectedStage == st ? AppPalette.cyan : AppPalette.slate)
                                .foregroundColor(selectedStage == st ? AppPalette.night : AppPalette.softWhite)
                                .cornerRadius(5)
                            }
                        }
                        .padding(.horizontal, 12)
                    }
                }

                List {
                    if filteredEntries.isEmpty {
                        Text("Записей в этом разделе пока нет.")
                            .foregroundColor(AppPalette.steelLight)
                            .listRowBackground(AppPalette.night)
                    } else {
                        ForEach(filteredEntries) { entry in
                            historyRow(entry)
                                .listRowBackground(AppPalette.slate)
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .background(AppPalette.night)
            }
            .padding(.top, 8)
            .background(AppPalette.night.ignoresSafeArea())
            .navigationTitle("Лог жизни (\(filteredEntries.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
        .onAppear {
            selectedStage = engine.state.stage
        }
    }

    private func historyRow(_ entry: DecisionLogEntry) -> some View {
        let tag = entry.isEcho ? " [Эхо]" : (entry.category == "food" ? " [Еда]" : (entry.isHeavy ? " [Цена]" : ""))
        let titleColor = entry.isEcho ? AppPalette.red : (entry.category == "food" ? AppPalette.green : (entry.isHeavy ? AppPalette.amber : AppPalette.softWhite))
        var parts: [String] = []
        for sk in StatKey.allCases {
            let dv = entry.delta[sk.rawValue] ?? 0
            if dv != 0 {
                parts.append(dv > 0 ? "+\(dv) \(sk.label)" : "\(dv) \(sk.label)")
            }
        }
        if abs(entry.qualityDelta) >= 0.5 {
            parts.append(String(format: "%@%.0f%% Пит.", entry.qualityDelta > 0 ? "+" : "", entry.qualityDelta))
        }
        if abs(entry.weightDeltaKg) >= 0.15 {
            parts.append(String(format: "%@%.1f кг", entry.weightDeltaKg > 0 ? "+" : "", entry.weightDeltaKg))
        }

        return VStack(alignment: .leading, spacing: 3) {
            Text("\(entry.age) лет, Н.\(entry.week) · \(entry.title)\(tag)")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(titleColor)
            if !parts.isEmpty {
                Text(parts.joined(separator: " | "))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(AppPalette.cyan)
            }
            ForEach(entry.setFlags, id: \.self) { fl in
                if let desc = FlagDescriptions.map[fl] {
                    Text("След: \(desc)")
                        .font(.system(size: 11))
                        .foregroundColor(AppPalette.skinLight)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Endings Gallery Sheet

private struct EndingsGallerySheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var engine: GameEngine

    var body: some View {
        NavigationStack {
            List(engine.endingsOrdered) { item in
                let unlocked = engine.unlockedEndings.contains(item.id)
                VStack(alignment: .leading, spacing: 4) {
                    Text(String(format: "%02d. %@", item.order, unlocked ? item.title : "???"))
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(unlocked ? (item.isGood ? AppPalette.amber : AppPalette.red) : AppPalette.steelLight)
                    Text(unlocked ? item.text : "Условие: \(item.hint)")
                        .font(.system(size: 12))
                        .foregroundColor(unlocked ? AppPalette.softWhite : AppPalette.coldGrey)
                }
                .padding(.vertical, 2)
                .listRowBackground(AppPalette.slate)
            }
            .scrollContentBackground(.hidden)
            .background(AppPalette.night.ignoresSafeArea())
            .navigationTitle("Концовки: \(engine.unlockedEndings.count) / \(engine.endingsOrdered.count)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Ending Sheet

private struct EndingSheet: View {
    @ObservedObject var engine: GameEngine

    var body: some View {
        let ending = engine.currentEnding
        let isGood = ending?.isGood ?? true
        let nut = engine.state.nutrition

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ending?.title ?? "Итог жизни")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundColor(isGood ? AppPalette.amber : AppPalette.red)
                            Text(ending?.subtitle ?? "")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(AppPalette.steelLight)
                        }
                        Spacer()
                        Text("Открыто \(engine.unlockedEndings.count) / \(engine.endingsOrdered.count)")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundColor(AppPalette.cyan)
                    }

                    Text("Прожито: \(engine.state.age) лет (\(engine.state.totalWeeks) нед.) · Причина: \(engine.state.deathCauseText.isEmpty ? "Итог жизненного пути" : engine.state.deathCauseText)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(AppPalette.skinLight)

                    Text(ending?.resolvedText(for: engine.state.age) ?? "")
                        .font(.system(size: 15))
                        .foregroundColor(AppPalette.softWhite)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Тело и питание в финале")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(AppPalette.green)
                        Text(String(format: "Рост: %d см | Вес: %.1f кг (ИМТ %.1f — %@) | Питание: %d%% | Успех: x%.2f",
                                    Int(nut.heightCm.rounded()), nut.weightKg, nut.bmi, nut.bmiLabel(age: engine.state.age),
                                    Int(nut.nutritionQuality.rounded()), nut.successModifier))
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(AppPalette.softWhite)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppPalette.slate)
                    .cornerRadius(8)

                    HStack(spacing: 6) {
                        ForEach(StatKey.allCases) { sk in
                            VStack(spacing: 2) {
                                Image(systemName: sk.symbolName)
                                    .font(.system(size: 12))
                                    .foregroundColor(sk.color)
                                Text("\(engine.state.statValue(sk))")
                                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                                    .foregroundColor(AppPalette.softWhite)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(AppPalette.slate)
                            .cornerRadius(6)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Ключевые моменты и эхо прошлых решений:")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(AppPalette.amber)
                        ForEach(engine.keyHistoryEntries) { entry in
                            Text("— [\(entry.age) л., Н.\(entry.week)] \(entry.consequenceNote.isEmpty ? entry.title : entry.consequenceNote)")
                                .font(.system(size: 12))
                                .foregroundColor(entry.isEcho ? AppPalette.red : (entry.isHeavy ? AppPalette.amber : AppPalette.softWhite))
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppPalette.slate)
                    .cornerRadius(8)

                    HStack(spacing: 8) {
                        Button("Галерея концовок") {
                            engine.showGallery = true
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(AppPalette.steelDark)
                        .foregroundColor(AppPalette.softWhite)
                        .cornerRadius(8)

                        Button("Новая жизнь") {
                            engine.startNewGame(preservePace: true)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(AppPalette.amber)
                        .foregroundColor(AppPalette.night)
                        .font(.system(size: 15, weight: .bold))
                        .cornerRadius(8)
                    }
                }
                .padding(14)
            }
            .background(AppPalette.night.ignoresSafeArea())
            .navigationTitle("Финал — \(AppConstants.appName)")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
