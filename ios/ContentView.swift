// The Cost — Native iPhone SwiftUI Interface (v1.5.0)

import SwiftUI
import UIKit

struct ContentView: View {
    @ObservedObject var engine: GameEngine

    private var activeSaturation: Double {
        if engine.dreamMix > 0.01 {
            return 1.0 - (0.95 * engine.dreamMix)
        }
        let mind = engine.state.statValue(.mind)
        if mind < 35 {
            return 0.38 + (0.55 - 0.38) * (Double(mind) / 35.0)
        }
        return engine.state.age <= 11 ? 1.05 : 1.0
    }

    var body: some View {
        ZStack {
            AppPalette.night.ignoresSafeArea()

            VStack(spacing: 6) {
                headerBar
                statsRow
                nutritionStrip
                relicBar
                sceneBlock
                choicesSection
                bottomLogBar
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .offset(engine.crisisShakeOffset)
            .saturation(activeSaturation)

            AtmosphereOverlayView(
                age: engine.state.age,
                mind: engine.state.statValue(.mind),
                enableFilmGrain: engine.meta.enableFilmGrain,
                dreamMix: engine.dreamMix
            )

            if let echo = engine.activeEcho {
                echoOverlay(echo)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }

            if !engine.state.pendingRelicID.isEmpty, let newDef = engine.pendingRelicDef {
                relicOverflowOverlay(newRelic: newDef)
                    .transition(.opacity)
            }

            if engine.showPause {
                pauseOverlay
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.22), value: engine.selectedChoiceID)
        .animation(.easeInOut(duration: 0.2), value: engine.activeEcho != nil)
        .animation(.easeInOut(duration: 0.2), value: engine.lastDeltaText)
        .animation(.easeInOut(duration: 0.2), value: engine.statusToastText)
        .animation(.easeInOut(duration: 0.2), value: engine.showPause)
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
        let gen = engine.state.generation
        let subtitleText: String = engine.state.isFastMode
            ? "Быстрый режим · Год \(engine.state.age) · \(engine.state.stage.title)"
            : "Возраст: \(engine.state.age) л. · Нед. \(engine.state.week) · \(engine.state.stage.title)"

        return HStack(spacing: 7) {
            AvatarPortraitView(
                age: engine.state.age,
                bmi: engine.state.nutrition.bmi,
                generation: gen,
                health: engine.state.statValue(.health)
            ) {
                engine.openNutritionTooltip()
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(AppConstants.appName)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(AppPalette.amber)
                        .lineLimit(1)
                    Text("v\(AppConstants.version)")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundColor(AppPalette.steelLight)
                        .lineLimit(1)
                    Text("Пок. \(gen)")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(gen >= 2 ? AppPalette.softYellow : AppPalette.steelLight)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(gen >= 2 ? AppPalette.softYellow.opacity(0.16) : AppPalette.slate)
                        .cornerRadius(4)
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(gen >= 2 ? AppPalette.softYellow : AppPalette.steelDark, lineWidth: 1)
                        )
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }

                Text(subtitleText)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(engine.state.isFastMode ? AppPalette.cyan : AppPalette.softWhite)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .layoutPriority(1)

            Spacer(minLength: 2)

            Button {
                engine.showHistory = true
            } label: {
                Label("Лог", systemImage: "clock.arrow.circlepath")
                    .font(.system(size: 11, weight: .semibold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 6)
                    .background(AppPalette.slate)
                    .foregroundColor(AppPalette.softWhite)
                    .cornerRadius(6)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(AppPalette.steelDark, lineWidth: 1))
            }
            .fixedSize()

            Menu {
                Section("Режим времени") {
                    Button {
                        engine.setFastMode(false)
                    } label: {
                        HStack {
                            Text("Обычный (По неделям)")
                            if !engine.state.isFastMode {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                    Button {
                        engine.setFastMode(true)
                    } label: {
                        HStack {
                            Text("Быстрый (По годам)")
                            if engine.state.isFastMode {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
                Section {
                    Button {
                        engine.showGallery = true
                    } label: {
                        Label(
                            "Галерея и достижения (\(engine.unlockedEndingsCount)/\(engine.endingsOrdered.count) · \(engine.unlockedAchievementsCount)/\(engine.totalAchievementsCount))",
                            systemImage: "trophy"
                        )
                    }
                    Button(role: .destructive) {
                        engine.startNewGame()
                    } label: {
                        Label("Новая жизнь", systemImage: "arrow.counterclockwise")
                    }
                }
            } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 32, height: 30)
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
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity)
            .background(AppPalette.slate.opacity(0.92))
            .cornerRadius(6)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(AppPalette.steelDark, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Flat-Vector Scene Banner + Floating Delta, Stage & Status Toasts

    private var sceneBlock: some View {
        SceneRenderer(
            stage: engine.state.stage,
            age: engine.state.age,
            heightCm: engine.state.nutrition.heightCm,
            bmi: engine.state.nutrition.bmi,
            health: engine.state.statValue(.health),
            mind: engine.state.statValue(.mind)
        )
        .frame(height: 118)
        .overlay(alignment: .topTrailing) {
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
        .overlay(alignment: .bottom) {
            if let toastMsg = engine.statusToastText {
                let isAchievement = toastMsg.localizedCaseInsensitiveContains("достиж")
                    || toastMsg.localizedCaseInsensitiveContains("получ")
                    || toastMsg.contains("🏆")
                let accent = isAchievement ? AppPalette.amber : AppPalette.cyan

                HStack(spacing: 5) {
                    Image(systemName: isAchievement ? "trophy.fill" : "forward.end.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(accent)
                    Text(toastMsg)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(isAchievement ? AppPalette.softYellow : AppPalette.softWhite)
                        .lineLimit(2)
                        .minimumScaleFactor(0.82)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(AppPalette.night.opacity(0.92))
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(accent, lineWidth: 1.2))
                .padding(.horizontal, 6)
                .padding(.bottom, 5)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
    }

    // MARK: - v1.5.0 4-Slot Heirloom Relic Bar

    private var relicBar: some View {
        HStack(spacing: 6) {
            Text("РЕЛИКВИИ")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(AppPalette.steelLight)
            ForEach(0..<AppConstants.maxRelicSlots, id: \.self) { idx in
                if idx < engine.state.equippedRelics.count {
                    let slot = engine.state.equippedRelics[idx]
                    Button {
                        engine.openRelicTooltip(slot)
                    } label: {
                        RelicIconView(relicID: slot.id, size: 28)
                            .overlay(
                                RoundedRectangle(cornerRadius: 5)
                                    .stroke(slot.inherited ? AppPalette.amber : AppPalette.green, lineWidth: 1.5)
                            )
                    }
                    .buttonStyle(.plain)
                } else {
                    RoundedRectangle(cornerRadius: 5)
                        .fill(AppPalette.night)
                        .frame(width: 28, height: 28)
                        .overlay(
                            RoundedRectangle(cornerRadius: 5)
                                .stroke(AppPalette.steelDark, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                        )
                }
            }
            Spacer()
            Button {
                engine.showPause = true
            } label: {
                Image(systemName: "pause.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(AppPalette.amber)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(AppPalette.slate)
                    .cornerRadius(6)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(AppPalette.steelDark, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(AppPalette.slate.opacity(0.65))
        .cornerRadius(7)
    }

    // MARK: - 2 Large Choices Separated by "ИЛИ" + Mode & Skip Controls + Dreams & Crises

    private var choicesSection: some View {
        let hasSpecial = engine.state.activeDream != nil || engine.state.activeCrisis != nil
        let controlsDisabled = engine.isTransitioning || engine.activeEcho != nil || engine.state.isGameOver || hasSpecial || !engine.state.pendingRelicID.isEmpty

        let headerTitle: String = {
            if let crisis = engine.state.activeCrisis { return "КРИЗИС: \(crisis.title)" }
            if let dream = engine.state.activeDream { return dream.prompt }
            return engine.state.isFastMode ? "Ветвь на год: 1 из 2" : "Дилемма недели: 1 из 2"
        }()

        let headerColor: Color = {
            if engine.state.activeCrisis != nil { return AppPalette.red }
            if engine.state.activeDream != nil { return AppPalette.dreamBorder }
            return engine.state.isFastMode ? AppPalette.cyan : AppPalette.amber
        }()

        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 5) {
                Text(headerTitle)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(headerColor)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: 4)

                if !hasSpecial {
                    Button {
                        engine.setFastMode(!engine.state.isFastMode)
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: engine.state.isFastMode ? "bolt.fill" : "calendar")
                                .font(.system(size: 9, weight: .bold))
                            Text(engine.state.isFastMode ? "Год" : "Нед.")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(engine.state.isFastMode ? AppPalette.cyan.opacity(0.18) : AppPalette.slate)
                        .foregroundColor(engine.state.isFastMode ? AppPalette.cyan : AppPalette.steelLight)
                        .cornerRadius(6)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(engine.state.isFastMode ? AppPalette.cyan : AppPalette.steelDark, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(controlsDisabled)
                    .fixedSize()

                    if !engine.state.isFastMode {
                        Button {
                            engine.skipUntilEvent()
                        } label: {
                            Text("Перемотать ▶▶")
                                .font(.system(size: 11, weight: .bold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(AppPalette.slate)
                                .foregroundColor(controlsDisabled ? AppPalette.coldGrey : AppPalette.amber)
                                .cornerRadius(6)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .stroke(controlsDisabled ? AppPalette.steelDark : AppPalette.amber.opacity(0.85), lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(controlsDisabled)
                        .fixedSize()
                    }
                }
            }

            if let crisis = engine.state.activeCrisis {
                VStack(spacing: 8) {
                    Text(crisis.prompt)
                        .font(.system(size: 12))
                        .foregroundColor(AppPalette.softWhite)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    CrisisBranchCardView(
                        branch: crisis.left,
                        slotIndex: 0,
                        isSelected: engine.selectedChoiceID == crisis.left.id,
                        isRejected: engine.rejectedChoiceID == crisis.left.id,
                        showGhost: engine.showGhostLabel && engine.rejectedChoiceID == crisis.left.id
                    ) {
                        engine.selectCrisisBranch(isLeft: true)
                    }

                    orDivider

                    CrisisBranchCardView(
                        branch: crisis.right,
                        slotIndex: 1,
                        isSelected: engine.selectedChoiceID == crisis.right.id,
                        isRejected: engine.rejectedChoiceID == crisis.right.id,
                        showGhost: engine.showGhostLabel && engine.rejectedChoiceID == crisis.right.id
                    ) {
                        engine.selectCrisisBranch(isLeft: false)
                    }
                }
                .frame(maxHeight: .infinity)
            } else if let dream = engine.state.activeDream {
                VStack(spacing: 10) {
                    DreamBranchCardView(branch: dream.left, slotIndex: 0) {
                        engine.selectDreamBranch(isLeft: true)
                    }

                    HStack(spacing: 10) {
                        Rectangle().fill(AppPalette.dreamBorder.opacity(0.4)).frame(height: 1)
                        Text("СОН")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(AppPalette.dreamBorder)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 2.5)
                            .background(AppPalette.dreamBg)
                            .cornerRadius(10)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(AppPalette.dreamBorder, lineWidth: 1))
                        Rectangle().fill(AppPalette.dreamBorder.opacity(0.4)).frame(height: 1)
                    }

                    DreamBranchCardView(branch: dream.right, slotIndex: 1) {
                        engine.selectDreamBranch(isLeft: false)
                    }
                }
                .frame(maxHeight: .infinity)
            } else if engine.currentChoices.count >= 2 {
                let leftChoice = engine.currentChoices[0]
                let rightChoice = engine.currentChoices[1]

                VStack(spacing: 8) {
                    ChoiceCardView(
                        choice: leftChoice,
                        slotIndex: 0,
                        isFastMode: engine.state.isFastMode,
                        isSelected: engine.selectedChoiceID == leftChoice.id,
                        isRejected: engine.rejectedChoiceID == leftChoice.id,
                        showGhost: engine.showGhostLabel && engine.rejectedChoiceID == leftChoice.id
                    ) {
                        engine.selectChoice(leftChoice)
                    }

                    orDivider

                    ChoiceCardView(
                        choice: rightChoice,
                        slotIndex: 1,
                        isFastMode: engine.state.isFastMode,
                        isSelected: engine.selectedChoiceID == rightChoice.id,
                        isRejected: engine.rejectedChoiceID == rightChoice.id,
                        showGhost: engine.showGhostLabel && engine.rejectedChoiceID == rightChoice.id
                    ) {
                        engine.selectChoice(rightChoice)
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private var orDivider: some View {
        HStack(spacing: 10) {
            Rectangle().fill(AppPalette.steelDark).frame(height: 1)
            Text("ИЛИ")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(AppPalette.amber)
                .padding(.horizontal, 10)
                .padding(.vertical, 2.5)
                .background(AppPalette.slate)
                .cornerRadius(10)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(AppPalette.amber, lineWidth: 1))
            Rectangle().fill(AppPalette.steelDark).frame(height: 1)
        }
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
        let isDream = lastEntry?.isDream ?? false

        return HStack(spacing: 8) {
            Text(lineText)
                .font(isDream ? .system(size: 11, weight: .medium).italic() : .system(size: 11, weight: .medium))
                .foregroundColor(isDream ? AppPalette.dreamBorder : AppPalette.steelLight)
                .lineLimit(1)
            Spacer(minLength: 4)
            Button("Открыть лог") {
                engine.showHistory = true
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(AppPalette.cyan)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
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
            .background(AppPalette.darkBrown)
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppPalette.red, lineWidth: 2))
            .padding(.horizontal, 20)
        }
    }

    // MARK: - v1.5.0 Relic Overflow Modal ("Оставить 4 вещи")

    private func relicOverflowOverlay(newRelic: RelicDef) -> some View {
        ZStack {
            AppPalette.night.opacity(0.84).ignoresSafeArea()

            VStack(alignment: .leading, spacing: 10) {
                Text("Оставить 4 вещи")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(AppPalette.amber)

                HStack(spacing: 10) {
                    RelicIconView(relicID: newRelic.id, size: 36)
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(AppPalette.green, lineWidth: 1.5))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Новая: \(newRelic.name)")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(AppPalette.softWhite)
                        Text(newRelic.passiveText)
                            .font(.system(size: 12))
                            .foregroundColor(AppPalette.green)
                    }
                }

                ForEach(Array(engine.state.equippedRelics.enumerated()), id: \.offset) { idx, slot in
                    let def = engine.relicDef(for: slot.id)
                    Button {
                        engine.resolveRelicOverflow(slotIndex: idx)
                    } label: {
                        HStack(spacing: 8) {
                            RelicIconView(relicID: slot.id, size: 24)
                            Text("Заменить: \(def?.name ?? slot.id)")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(AppPalette.softWhite)
                            Spacer()
                        }
                        .padding(8)
                        .background(AppPalette.night)
                        .cornerRadius(7)
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(AppPalette.steelDark, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                Button("Отказаться от новой") {
                    engine.resolveRelicOverflow(slotIndex: -1)
                }
                .font(.system(size: 13, weight: .bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(AppPalette.steelDark)
                .foregroundColor(AppPalette.softWhite)
                .cornerRadius(8)
            }
            .padding(16)
            .background(AppPalette.slate)
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppPalette.amber, lineWidth: 2))
            .padding(.horizontal, 20)
        }
    }

    // MARK: - v1.5.0 Pause Overlay

    private var pauseOverlay: some View {
        ZStack {
            AppPalette.night.opacity(0.84).ignoresSafeArea()

            VStack(spacing: 10) {
                Text("ПАУЗА · v\(AppConstants.version)")
                    .font(.system(size: 18, weight: .bold, design: .monospaced))
                    .foregroundColor(AppPalette.amber)

                Button {
                    engine.setFilmGrain(!engine.meta.enableFilmGrain)
                } label: {
                    Text(engine.meta.enableFilmGrain ? "Зернистость плёнки: ВКЛ" : "Зернистость плёнки: ВЫКЛ")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(AppPalette.night)
                        .foregroundColor(AppPalette.softWhite)
                        .cornerRadius(8)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppPalette.steelDark, lineWidth: 1))
                }
                .buttonStyle(.plain)

                Button {
                    engine.setFastMode(!engine.state.isFastMode)
                } label: {
                    Text(engine.state.isFastMode ? "Режим: Быстрый (+1 год)" : "Режим: Обычный (+1 нед.)")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(AppPalette.night)
                        .foregroundColor(AppPalette.cyan)
                        .cornerRadius(8)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppPalette.cyan.opacity(0.6), lineWidth: 1))
                }
                .buttonStyle(.plain)

                Button {
                    engine.showPause = false
                    engine.showGallery = true
                } label: {
                    Text("Галерея и достижения")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(AppPalette.steelDark)
                        .foregroundColor(AppPalette.softWhite)
                        .cornerRadius(8)
                }
                .buttonStyle(.plain)

                Button("Продолжить") {
                    engine.showPause = false
                }
                .font(.system(size: 14, weight: .bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(AppPalette.amber)
                .foregroundColor(AppPalette.night)
                .cornerRadius(8)
            }
            .padding(18)
            .background(AppPalette.slate)
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppPalette.amber, lineWidth: 2))
            .padding(.horizontal, 26)
        }
    }
}

// MARK: - Large Dilemma Choice Card

private struct ChoiceCardView: View {
    let choice: WeekChoice
    let slotIndex: Int
    let isFastMode: Bool
    let isSelected: Bool
    let isRejected: Bool
    let showGhost: Bool
    let action: () -> Void

    private var borderColor: Color {
        if isSelected { return AppPalette.softYellow }
        if choice.fatalChance > 0.0 { return AppPalette.red }
        if choice.hasEcho || choice.isHeavy || choice.isImportant { return AppPalette.amber }
        if choice.isFood { return AppPalette.green }
        if isFastMode { return AppPalette.cyan.opacity(0.65) }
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
        return isFastMode ? "Определяет вектор и цену всего года." : "Влияет на запас сил и ход недели."
    }

    var body: some View {
        ZStack {
            Button(action: action) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Image(systemName: choice.categorySymbol)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(choice.isFood ? AppPalette.green : (choice.category == "risk" ? AppPalette.red : AppPalette.cyan))
                        Text(choice.categoryLabel)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(choice.isFood ? AppPalette.green : (choice.category == "risk" ? AppPalette.red : AppPalette.cyan))
                            .lineLimit(1)
                        if isFastMode {
                            badge("Ветвь на год", color: AppPalette.cyan)
                        }
                        Spacer(minLength: 4)
                        Text("[\(slotIndex + 1)]")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(AppPalette.amber)
                    }

                    Text(choice.title)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(AppPalette.softWhite)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Text(contextLine)
                        .font(.system(size: 12))
                        .foregroundColor(AppPalette.steelLight)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)

                    Spacer(minLength: 2)

                    if !choice.proText.isEmpty {
                        Text("Плюс: \(choice.proText)")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(AppPalette.green)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    if !choice.conText.isEmpty {
                        Text("Цена: \(choice.conText)")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(choice.isHeavy ? AppPalette.amber : AppPalette.red)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }

                    HStack(spacing: 4) {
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
                        Spacer(minLength: 0)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(isSelected ? AppPalette.steelDark : (choice.isFood ? AppPalette.foodTint : AppPalette.slate))
                .cornerRadius(10)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(borderColor, lineWidth: isSelected ? 2.5 : 1.5))
                .saturation(isRejected ? 0.15 : 1.0)
                .opacity(isRejected ? 0.35 : 1.0)
                .offset(y: isSelected ? -6 : (isRejected ? 8 : 0))
            }
            .buttonStyle(.plain)

            if showGhost {
                Text("А что, если бы?..")
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundColor(AppPalette.softWhite.opacity(0.92))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(AppPalette.night.opacity(0.82))
                    .cornerRadius(6)
                    .allowsHitTesting(false)
            }
        }
        .animation(.easeOut(duration: 0.22), value: isSelected)
        .animation(.easeOut(duration: 0.25), value: isRejected)
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(color)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(AppPalette.night.opacity(0.9))
            .cornerRadius(4)
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(color, lineWidth: 1))
    }
}

// MARK: - v1.5.0 Dream Card (Strict Monochrome, Zero Numbers/Hints)

private struct DreamBranchCardView: View {
    let branch: DreamBranch
    let slotIndex: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("СОН")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(AppPalette.dreamBorder)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(AppPalette.dreamBorder, lineWidth: 1))
                    Spacer()
                    Text("[\(slotIndex + 1)]")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(AppPalette.dreamBorder.opacity(0.75))
                }
                Spacer(minLength: 4)
                Text(branch.text)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundColor(AppPalette.dreamBorder)
                    .multilineTextAlignment(.leading)
                    .lineLimit(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 4)
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(AppPalette.dreamBg)
            .cornerRadius(10)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(AppPalette.dreamBorder, lineWidth: 2))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - v1.5.0 Crisis Fork Card (Crimson #8B2635 Border)

private struct CrisisBranchCardView: View {
    let branch: CrisisBranch
    let slotIndex: Int
    let isSelected: Bool
    let isRejected: Bool
    let showGhost: Bool
    let action: () -> Void

    var body: some View {
        ZStack {
            Button(action: action) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(AppPalette.red)
                        Text("КРИЗИС")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(AppPalette.red)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(AppPalette.crimson.opacity(0.35))
                            .cornerRadius(4)
                            .overlay(RoundedRectangle(cornerRadius: 4).stroke(AppPalette.red, lineWidth: 1))
                        Spacer()
                        Text("[\(slotIndex + 1)]")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(AppPalette.amber)
                    }

                    Text(branch.title)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(AppPalette.softWhite)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Spacer(minLength: 2)

                    if !branch.proText.isEmpty {
                        Text("Плюс: \(branch.proText)")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(AppPalette.green)
                            .lineLimit(1)
                    }
                    if !branch.conText.isEmpty {
                        Text("Цена: \(branch.conText)")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(AppPalette.red)
                            .lineLimit(1)
                    }

                    HStack(spacing: 4) {
                        ForEach(branch.affectedStatKeys) { sk in
                            Image(systemName: sk.symbolName)
                                .font(.system(size: 11))
                                .foregroundColor(sk.color)
                        }
                        Spacer()
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(AppPalette.crisisBg)
                .cornerRadius(10)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(isSelected ? AppPalette.red : AppPalette.crimson, lineWidth: isSelected ? 2.5 : 2))
                .saturation(isRejected ? 0.15 : 1.0)
                .opacity(isRejected ? 0.35 : 1.0)
                .offset(y: isSelected ? -6 : (isRejected ? 8 : 0))
            }
            .buttonStyle(.plain)

            if showGhost {
                Text("А что, если бы?..")
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundColor(AppPalette.softWhite.opacity(0.92))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(AppPalette.night.opacity(0.82))
                    .cornerRadius(6)
                    .allowsHitTesting(false)
            }
        }
        .animation(.easeOut(duration: 0.22), value: isSelected)
        .animation(.easeOut(duration: 0.25), value: isRejected)
    }
}

// MARK: - Stat, Nutrition & Relic Tooltip Sheet

private struct TooltipSheet: View {
    @Environment(\.dismiss) private var dismiss
    let context: TooltipContext

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                if let rid = context.relicID {
                    RelicIconView(relicID: rid, size: 28)
                } else {
                    Image(systemName: context.iconSystemName)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(AppPalette.cyan)
                }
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
        let isCrisis = entry.category == "crisis"
        let tag = entry.isDream ? " [Сон]" : (isCrisis ? " [Кризис]" : (entry.isEcho ? " [Эхо]" : (entry.category == "food" ? " [Еда]" : (entry.isHeavy ? " [Цена]" : ""))))
        let titleColor: Color = entry.isDream ? AppPalette.dreamBorder : (isCrisis || entry.isEcho ? AppPalette.red : (entry.category == "food" ? AppPalette.green : (entry.isHeavy ? AppPalette.amber : AppPalette.softWhite)))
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
                .font(entry.isDream ? .system(size: 13, weight: .semibold).italic() : .system(size: 13, weight: .semibold))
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

// MARK: - Gallery & Achievements Sheet

private enum GalleryTab {
    case endings
    case achievements
}

private struct EndingsGallerySheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var engine: GameEngine

    @State private var activeTab: GalleryTab = .endings

    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "person.3.sequence.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(AppPalette.amber)
                    Text("Пок. макс: \(engine.meta.maxGeneration) · Попыток: \(engine.meta.totalRuns)")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundColor(AppPalette.softWhite)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(AppPalette.slate)
                .cornerRadius(8)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppPalette.steelDark, lineWidth: 1))
                .padding(.horizontal, 12)

                HStack(spacing: 6) {
                    galleryTabButton(
                        title: "Концовки (\(engine.unlockedEndingsCount)/\(engine.endingsOrdered.count))",
                        systemImage: "flag.checkered",
                        tab: .endings
                    )
                    galleryTabButton(
                        title: "Достижения (\(engine.unlockedAchievementsCount)/\(engine.totalAchievementsCount))",
                        systemImage: "trophy.fill",
                        tab: .achievements
                    )
                }
                .padding(.horizontal, 12)

                if activeTab == .endings {
                    List(engine.endingsOrdered) { item in
                        let unlocked = engine.isEndingUnlocked(item.id)
                        let unlockMeta = engine.endingUnlockMeta(item.id)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text(String(format: "%02d. %@", item.order, unlocked ? item.title : "???"))
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(unlocked ? (item.isGood ? AppPalette.amber : AppPalette.red) : AppPalette.steelLight)
                                Spacer()
                                Image(systemName: unlocked ? "checkmark.circle.fill" : "lock.fill")
                                    .font(.system(size: 12))
                                    .foregroundColor(unlocked ? AppPalette.green : AppPalette.coldGrey)
                            }
                            Text(unlocked ? item.text : "Условие: \(item.hint)")
                                .font(.system(size: 12))
                                .foregroundColor(unlocked ? AppPalette.softWhite : AppPalette.coldGrey)
                            if unlocked, let meta = unlockMeta {
                                Text("Открыто: \(meta.date) · Пок. \(meta.generation) · \(meta.age) л.")
                                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                                    .foregroundColor(AppPalette.cyan)
                            }
                        }
                        .padding(.vertical, 3)
                        .listRowBackground(AppPalette.slate)
                    }
                    .scrollContentBackground(.hidden)
                    .background(AppPalette.night)
                } else {
                    List(AchievementDef.all, id: \.id) { ach in
                        let unlocked = engine.isAchievementUnlocked(ach.id)
                        let unlockMeta = engine.achievementUnlockMeta(ach.id)

                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: unlocked ? "checkmark.seal.fill" : "lock.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(unlocked ? AppPalette.amber : AppPalette.coldGrey)
                                .frame(width: 22)
                                .padding(.top, 2)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(ach.title)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(unlocked ? AppPalette.softYellow : AppPalette.steelLight)
                                Text(ach.desc)
                                    .font(.system(size: 12))
                                    .foregroundColor(unlocked ? AppPalette.softWhite : AppPalette.coldGrey)
                                if unlocked, let meta = unlockMeta {
                                    Text("Получено: \(meta.date) · Пок. \(meta.generation)")
                                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                                        .foregroundColor(AppPalette.cyan)
                                }
                            }
                        }
                        .padding(.vertical, 3)
                        .listRowBackground(AppPalette.slate)
                    }
                    .scrollContentBackground(.hidden)
                    .background(AppPalette.night)
                }
            }
            .padding(.top, 8)
            .background(AppPalette.night.ignoresSafeArea())
            .navigationTitle("Галерея и достижения")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }

    private func galleryTabButton(title: String, systemImage: String, tab: GalleryTab) -> some View {
        let isActive = activeTab == tab
        return Button {
            activeTab = tab
        } label: {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .bold))
                Text(title)
                    .font(.system(size: 12, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .background(isActive ? AppPalette.amber : AppPalette.slate)
            .foregroundColor(isActive ? AppPalette.night : AppPalette.softWhite)
            .cornerRadius(7)
            .overlay(
                RoundedRectangle(cornerRadius: 7)
                    .stroke(isActive ? AppPalette.amber : AppPalette.steelDark, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Ending Sheet

private struct EndingSheet: View {
    @ObservedObject var engine: GameEngine

    @State private var graphMode: LifeGraphMode = .stats
    @State private var showLocalGallery: Bool = false

    var body: some View {
        let ending = engine.currentEnding
        let isGood = ending?.isGood ?? true
        let nut = engine.state.nutrition

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(ending?.title ?? "Итог жизни")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(isGood ? AppPalette.amber : AppPalette.red)
                        if let subtitle = ending?.subtitle, !subtitle.isEmpty {
                            Text(subtitle)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(AppPalette.steelLight)
                        }
                        Text("Концовки \(engine.unlockedEndingsCount)/\(engine.endingsOrdered.count) · Дост. \(engine.unlockedAchievementsCount)/\(engine.totalAchievementsCount) · Пок. \(engine.state.generation)")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(AppPalette.cyan)
                            .padding(.top, 2)
                    }

                    Text("Поколение \(engine.state.generation) · Прожито: \(engine.state.age) л. (\(engine.state.totalWeeks) нед.) · Причина: \(engine.state.deathCauseText.isEmpty ? "Итог жизненного пути" : engine.state.deathCauseText)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(AppPalette.skinLight)

                    Text(ending?.resolvedText(for: engine.state.age) ?? "")
                        .font(.system(size: 15))
                        .foregroundColor(AppPalette.softWhite)

                    if let missed = engine.topMissedTurn {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("УПУЩЕННЫЙ ПОВОРОТ")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(AppPalette.amber)
                            Text(missed.endingText)
                                .font(.system(size: 13))
                                .foregroundColor(AppPalette.softWhite)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(hex: 0x1B1F33))
                        .cornerRadius(8)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppPalette.amber.opacity(0.85), lineWidth: 1.5))
                    }

                    // Life Graph Card
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "chart.xyaxis.line")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(AppPalette.cyan)
                            Text("График жизни")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(AppPalette.amber)
                            Spacer()
                            HStack(spacing: 4) {
                                graphModeButton(.stats)
                                graphModeButton(.body)
                            }
                        }

                        LifeGraphView(points: engine.state.yearlyHistory, mode: graphMode)
                            .frame(height: 132)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppPalette.slate)
                    .cornerRadius(8)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppPalette.steelDark, lineWidth: 1))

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

                    VStack(spacing: 8) {
                        if engine.canStartChildGeneration {
                            Button {
                                engine.startChildGeneration()
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "figure.2.and.child.holdinghands")
                                        .font(.system(size: 14, weight: .bold))
                                    Text("Начать за своего ребёнка (Пок. \(engine.state.generation + 1))")
                                        .font(.system(size: 14, weight: .bold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(AppPalette.green)
                                .foregroundColor(AppPalette.night)
                                .cornerRadius(8)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(AppPalette.softYellow.opacity(0.85), lineWidth: 1.5)
                                )
                            }
                            .buttonStyle(.plain)
                        }

                        HStack(spacing: 8) {
                            Button("Галерея") {
                                showLocalGallery = true
                            }
                            .font(.system(size: 14, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(AppPalette.steelDark)
                            .foregroundColor(AppPalette.softWhite)
                            .cornerRadius(8)

                            Button("Новая жизнь") {
                                engine.startNewGame()
                            }
                            .font(.system(size: 15, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(AppPalette.amber)
                            .foregroundColor(AppPalette.night)
                            .cornerRadius(8)
                        }
                    }
                }
                .padding(14)
            }
            .background(AppPalette.night.ignoresSafeArea())
            .navigationTitle("Финал — \(AppConstants.appName)")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showLocalGallery) {
                EndingsGallerySheet(engine: engine)
            }
        }
    }

    private func graphModeButton(_ mode: LifeGraphMode) -> some View {
        let isActive = graphMode == mode
        return Button(mode.title) {
            graphMode = mode
        }
        .font(.system(size: 11, weight: .bold))
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(isActive ? AppPalette.cyan : AppPalette.night)
        .foregroundColor(isActive ? AppPalette.night : AppPalette.steelLight)
        .cornerRadius(5)
        .overlay(
            RoundedRectangle(cornerRadius: 5)
                .stroke(isActive ? AppPalette.cyan : AppPalette.steelDark, lineWidth: 1)
        )
        .buttonStyle(.plain)
    }
}
