// The Cost — Game Engine, Event DB, Two-Stage Generator, Nutrition, Dreams, Relics, Crises & Persistence (v1.5.0)

import AudioToolbox
import Foundation
import SwiftUI
import UIKit

@MainActor
final class GameEngine: ObservableObject {
    private static let saveKey = "the_cost_ios_state_v1_5_0"
    private static let legacySaveKey14 = "the_cost_ios_state_v1_4_0"
    private static let metaKey = "the_cost_ios_meta_v1_5_0"
    private static let legacyMetaKey14 = "the_cost_ios_meta_v1_4_0"
    private static let legacyMetaKey = "the_cost_ios_meta_v1_3_0"

    @Published var state: GameState = GameState()
    @Published var currentWeekPool: [WeekChoice] = []
    @Published var currentChoices: [WeekChoice] = []
    @Published var meta: MetaProgressData = MetaProgressData()
    @Published var activeTooltip: TooltipContext? = nil
    @Published var activeEcho: EchoAlert? = nil
    @Published var showHistory: Bool = false
    @Published var showGallery: Bool = false
    @Published var showEnding: Bool = false
    @Published var showPause: Bool = false
    @Published var stageBannerText: String? = nil
    @Published var lastDeltaText: String? = nil
    @Published var statusToastText: String? = nil
    @Published var selectedChoiceID: String? = nil
    @Published var rejectedChoiceID: String? = nil
    @Published var showGhostLabel: Bool = false
    @Published var crisisShakeOffset: CGSize = .zero
    @Published var dreamMix: Double = 0.0
    @Published var isTransitioning: Bool = false
    @Published var availableUpdate: UpdateInfo? = nil

    private(set) var choicesByStage: [LifeStage: [WeekChoice]] = [:]
    private(set) var choicesByID: [String: WeekChoice] = [:]
    private(set) var allChoices: [WeekChoice] = []
    private(set) var endingsOrdered: [EndingItem] = []
    private(set) var endingsByID: [String: EndingItem] = [:]
    private(set) var dreams: [DreamEvent] = []
    private(set) var relicsCatalog: [String: RelicDef] = [:]
    private(set) var crises: [CrisisEvent] = []

    private let impactLight = UIImpactFeedbackGenerator(style: .light)
    private let impactMedium = UIImpactFeedbackGenerator(style: .medium)
    private let impactHeavy = UIImpactFeedbackGenerator(style: .heavy)
    private var deltaTask: Task<Void, Never>? = nil
    private var stageTask: Task<Void, Never>? = nil
    private var statusTask: Task<Void, Never>? = nil
    private var pendingEchoAlerts: [EchoAlert] = []
    private var lastUnlockedAchievementTitle: String? = nil

    private struct StepResult {
        let ended: Bool
        let stageChanged: Bool
        let firedEcho: ScheduledEcho?
        let firedCrisis: Bool
        let firedDream: Bool
    }

    init() {
        impactLight.prepare()
        impactMedium.prepare()
        impactHeavy.prepare()
        loadDatabases()
        loadMeta()
        if var saved = loadSavedState() {
            saved.stage = LifeStage.forAge(saved.age)
            state = saved
            syncRelicBonusToNutrition()
            recomputeNutritionMetrics(&state.nutrition)
            if state.yearlyHistory.isEmpty {
                state.yearlyHistory.append(makeYearlyPoint(for: state))
            }
            restoreOrGenerateChoices()
            dreamMix = state.activeDream != nil ? 1.0 : 0.0
            if state.isGameOver && !state.currentEndingID.isEmpty {
                showEnding = true
            }
        } else {
            startNewGame()
        }
        checkForUpdates()
    }

    // MARK: - Public Computed & Meta Helpers

    var unlockedEndingsCount: Int {
        meta.unlockedEndings.count
    }

    var unlockedAchievementsCount: Int {
        meta.unlockedAchievements.count
    }

    var totalAchievementsCount: Int {
        AchievementDef.all.count
    }

    var canStartChildGeneration: Bool {
        state.flags.contains("has_child") || state.flags.contains("married") || state.age >= 22
    }

    var currentEnding: EndingItem? {
        endingsByID[state.currentEndingID] ?? endingsByID["ordinary_life"]
    }

    var topMissedTurn: MissedTurnRecord? {
        guard !state.missedTurns.isEmpty else { return nil }
        var best = state.missedTurns[0]
        for entry in state.missedTurns.dropFirst() {
            if entry.priority > best.priority {
                best = entry
            } else if entry.priority == best.priority {
                if entry.effectSum >= best.effectSum {
                    best = entry
                }
            }
        }
        return best
    }

    var pendingRelicDef: RelicDef? {
        guard !state.pendingRelicID.isEmpty else { return nil }
        return relicsCatalog[state.pendingRelicID]
    }

    var totalRelicSuccessBonus: Double {
        let sum = state.equippedRelics.reduce(0.0) { acc, slot in
            acc + (relicsCatalog[slot.id]?.modifiers.successBonus ?? 0.0)
        }
        return min(max(sum, -0.25), 0.35)
    }

    var relicMindLossMult: Double {
        let prod = state.equippedRelics.reduce(1.0) { acc, slot in
            acc * (relicsCatalog[slot.id]?.modifiers.mindLossMult ?? 1.0)
        }
        return min(max(prod, 0.45), 1.5)
    }

    var relicShadowGainMult: Double {
        let prod = state.equippedRelics.reduce(1.0) { acc, slot in
            acc * (relicsCatalog[slot.id]?.modifiers.shadowGainMult ?? 1.0)
        }
        return min(max(prod, 0.35), 1.5)
    }

    var relicGoodEchoChanceBonus: Double {
        let sum = state.equippedRelics.reduce(0.0) { acc, slot in
            acc + (relicsCatalog[slot.id]?.modifiers.goodEchoChanceBonus ?? 0.0)
        }
        return min(max(sum, 0.0), 0.45)
    }

    var keyHistoryEntries: [DecisionLogEntry] {
        let important = state.history.filter { $0.isEcho || $0.isHeavy || $0.isDream || !$0.setFlags.isEmpty }
        let others = state.history.filter { !$0.isEcho && !$0.isHeavy && !$0.isDream && $0.setFlags.isEmpty }
        var picked = Array(important.suffix(8))
        let rem = 8 - picked.count
        if rem > 0 {
            picked.append(contentsOf: others.suffix(rem))
        }
        return picked
    }

    func isEndingUnlocked(_ id: String) -> Bool {
        meta.unlockedEndings[id] != nil
    }

    func endingUnlockMeta(_ id: String) -> EndingUnlockMeta? {
        meta.unlockedEndings[id]
    }

    func isAchievementUnlocked(_ id: String) -> Bool {
        meta.unlockedAchievements[id] != nil
    }

    func achievementUnlockMeta(_ id: String) -> AchievementUnlockMeta? {
        meta.unlockedAchievements[id]
    }

    func relicDef(for id: String) -> RelicDef? {
        relicsCatalog[id]
    }

    func setFilmGrain(_ enabled: Bool) {
        meta.enableFilmGrain = enabled
        saveMeta()
    }

    // MARK: - Bundle Loading

    private func loadJSONData(named resource: String) -> Data? {
        if let url = Bundle.main.url(forResource: resource, withExtension: "json") {
            return try? Data(contentsOf: url)
        }
        if let url = Bundle.main.url(forResource: resource, withExtension: "json", subdirectory: "Resources") {
            return try? Data(contentsOf: url)
        }
        return nil
    }

    private func loadDatabases() {
        let decoder = JSONDecoder()
        choicesByStage = [:]
        choicesByID = [:]
        allChoices = []

        for stage in LifeStage.allCases {
            var stageItems: [WeekChoice] = []
            if let data = loadJSONData(named: stage.jsonResourceName),
               let decoded = try? decoder.decode([WeekChoice].self, from: data) {
                for item in decoded {
                    if choicesByID[item.id] == nil {
                        choicesByID[item.id] = item
                        stageItems.append(item)
                        allChoices.append(item)
                    }
                }
            }
            choicesByStage[stage] = stageItems
        }

        endingsOrdered = []
        endingsByID = [:]
        if let data = loadJSONData(named: "endings"),
           let decoded = try? decoder.decode([EndingItem].self, from: data) {
            endingsOrdered = decoded.sorted { $0.order < $1.order }
            for item in endingsOrdered {
                endingsByID[item.id] = item
            }
        }

        dreams = []
        if let data = loadJSONData(named: "dreams"),
           let decoded = try? decoder.decode([DreamEvent].self, from: data) {
            dreams = decoded
        }

        relicsCatalog = [:]
        if let data = loadJSONData(named: "relics"),
           let decoded = try? decoder.decode([RelicDef].self, from: data) {
            for r in decoded {
                relicsCatalog[r.id] = r
            }
        }

        crises = []
        if let data = loadJSONData(named: "crises"),
           let decoded = try? decoder.decode([CrisisEvent].self, from: data) {
            crises = decoded
        }
    }

    // MARK: - Game Lifecycle

    func startNewGame() {
        var next = GameState()
        next.isFastMode = meta.isFastMode
        next.generation = 1
        next.nutrition.geneticPotentialCm = min(
            max(AppConstants.defaultGeneticCm + Double.random(in: -4.0...5.0), 162.0),
            192.0
        )
        recomputeNutritionMetrics(&next.nutrition)

        resetTransientUIState()
        state = next
        meta.totalRuns += 1
        recordGeneration(state.generation)
        recordYearlyPoint()
        generateAndStoreWeekChoices()
        saveState()
        impactLight.impactOccurred()
    }

    func startChildGeneration() {
        let prevMoney = state.statValue(.money)
        let prevMorality = state.statValue(.morality)
        let prevHeight = state.nutrition.heightCm
        let prevQuality = state.nutrition.nutritionQuality
        let hadDebt = state.flags.contains("has_debt") || state.flags.contains("took_shady_loan")
        let hadShady = state.flags.contains("shady_past")
        let nextGen = state.generation + 1

        let share = Double.random(in: 0.20...0.40)
        let inheritedMoney = min(max(Int((Double(prevMoney) * share).rounded()) + 14, 15), 65)
        let moralityShift = Int((Double(prevMorality - 50) * 0.30).rounded())
        let inheritedMorality = min(max(60 + moralityShift, 35), 85)
        let childPotential = min(
            max((prevHeight * 0.55) + (AppConstants.defaultGeneticCm * 0.45) + Double.random(in: -2.0...3.0), 165.0),
            190.0
        )

        var next = GameState()
        next.isFastMode = meta.isFastMode
        next.generation = nextGen
        next.stats[StatKey.money.rawValue] = inheritedMoney
        next.stats[StatKey.morality.rawValue] = inheritedMorality
        next.nutrition.geneticPotentialCm = childPotential
        recomputeNutritionMetrics(&next.nutrition)

        resetTransientUIState()
        state = next

        // Inherit up to 2 heirloom relics from parent's lineage.
        if !meta.lineageRelics.isEmpty {
            state.equippedRelics = Array(meta.lineageRelics.prefix(AppConstants.maxInheritedRelics))
            syncRelicBonusToNutrition()
            recomputeNutritionMetrics(&state.nutrition)
        }

        meta.totalRuns += 1
        recordGeneration(state.generation)
        checkLiveAchievements()

        // Queue strictly 1-2 hereditary echoes from parent's life.
        let sourceLabel = "Наследие (Пок. \(state.generation - 1))"
        var queued = 0
        if hadDebt || hadShady {
            scheduleEcho(
                EchoTemplate(
                    delayMinWeeks: 8,
                    delayMaxWeeks: 28,
                    title: "Старые долги семьи",
                    logNote: "Всплыли старые обязательства прошлого поколения — пришлось закрыть часть счетов.",
                    effects: ["money": -12, "mind": -6]
                ),
                currentTotalWeeks: state.totalWeeks,
                sourceTitle: sourceLabel
            )
            queued += 1
        }
        if queued < 2 && prevQuality >= 68.0 {
            scheduleEcho(
                EchoTemplate(
                    delayMinWeeks: 6,
                    delayMaxWeeks: 22,
                    title: "Семейная привычка есть нормально",
                    logNote: "С детства усвоенный режим питания помогает держать силы и голову.",
                    effects: ["health": 8, "mind": 5],
                    nutrition: NutritionDelta(qualityDelta: 10.0, weightDeltaKg: 0.0, heightBonusCm: 0.3, successBonus: 0.02)
                ),
                currentTotalWeeks: state.totalWeeks,
                sourceTitle: sourceLabel
            )
            queued += 1
        }
        if queued < 2 && (queued == 0 || prevMorality >= 72) {
            scheduleEcho(
                EchoTemplate(
                    delayMinWeeks: 10,
                    delayMaxWeeks: 30,
                    title: "Уважение к фамилии",
                    logNote: "Старые знакомые родителя помогли словом и поддержали в нужный момент.",
                    effects: ["bonds": 10, "morality": 5, "money": 6]
                ),
                currentTotalWeeks: state.totalWeeks,
                sourceTitle: sourceLabel
            )
            queued += 1
        }
        if queued < 2 {
            scheduleEcho(
                EchoTemplate(
                    delayMinWeeks: 16,
                    delayMaxWeeks: 40,
                    title: "Семейные записки и опыт",
                    logNote: "Перечитав старые записи прошлого поколения, ты вовремя избежал лишней ошибки.",
                    effects: ["mind": 7, "money": 4]
                ),
                currentTotalWeeks: state.totalWeeks,
                sourceTitle: sourceLabel
            )
            queued += 1
        }

        var startDelta: [String: Int] = [:]
        let moneyDelta = inheritedMoney - StatKey.money.startValue
        let moralityDelta = inheritedMorality - StatKey.morality.startValue
        if moneyDelta != 0 { startDelta[StatKey.money.rawValue] = moneyDelta }
        if moralityDelta != 0 { startDelta[StatKey.morality.rawValue] = moralityDelta }

        state.history.append(
            DecisionLogEntry(
                age: 0,
                week: 1,
                stage: .infant,
                title: "Поколение \(state.generation): начало новой ветви",
                category: "family",
                isHeavy: true,
                isEcho: false,
                delta: startDelta,
                qualityDelta: 0,
                weightDeltaKg: 0,
                setFlags: [],
                consequenceNote: String(
                    format: "Старт Пок. %d (потенциал роста %.0f см, Деньги %d, Мораль %d).",
                    state.generation,
                    childPotential,
                    inheritedMoney,
                    inheritedMorality
                )
            )
        )

        recordYearlyPoint()
        showStageBanner("Поколение \(state.generation) · \(state.stage.title)")
        generateAndStoreWeekChoices()
        saveState()
        impactMedium.impactOccurred()
    }

    func setFastMode(_ fast: Bool) {
        guard state.isFastMode != fast || meta.isFastMode != fast else { return }
        state.isFastMode = fast
        meta.isFastMode = fast
        saveMeta()
        showStatusToast(fast ? "Быстрый режим (1 год = 1 выбор)" : "Обычный режим (по неделям)")
        if !state.isGameOver && !state.history.isEmpty {
            generateAndStoreWeekChoices()
        }
        saveState()
        impactLight.impactOccurred()
    }

    func selectChoice(_ choice: WeekChoice) {
        guard !isTransitioning && !state.isGameOver && activeEcho == nil && state.activeDream == nil && state.activeCrisis == nil && state.pendingRelicID.isEmpty else { return }
        let rejected = currentChoices.first { $0.id != choice.id }
        isTransitioning = true
        selectedChoiceID = choice.id
        rejectedChoiceID = rejected?.id
        withAnimation(.easeOut(duration: 0.20)) {
            showGhostLabel = rejected != nil
        }
        impactLight.impactOccurred()
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 750_000_000)
            guard let self = self else { return }
            self.showGhostLabel = false
            self.applyChoice(choice, rejected: rejected)
            self.selectedChoiceID = nil
            self.rejectedChoiceID = nil
            self.isTransitioning = false
        }
    }

    func applyChoice(_ choice: WeekChoice, rejected: WeekChoice? = nil) {
        let inferredRejected = rejected ?? currentChoices.first { $0.id != choice.id }
        if let rej = inferredRejected {
            recordMissedTurn(chosenTitle: choice.title, rejected: rej)
        }
        _ = resolveStep(choice: choice, yearlyStep: state.isFastMode, silent: false)
    }

    func selectDreamBranch(isLeft: Bool) {
        guard !isTransitioning && !state.isGameOver, let dream = state.activeDream else { return }
        isTransitioning = true
        impactLight.impactOccurred()
        withAnimation(.easeInOut(duration: 0.35)) {
            dreamMix = 0.0
        }
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard let self = self else { return }
            self.applyDreamBranch(dream: dream, isLeft: isLeft)
            self.isTransitioning = false
        }
    }

    private func applyDreamBranch(dream: DreamEvent, isLeft: Bool) {
        let branch = isLeft ? dream.left : dream.right
        var appliedDelta: [String: Int] = [:]
        for (rawKey, rawVal) in branch.effects where rawVal != 0 {
            let normKey = normalizeStatKey(rawKey)
            let finalDv = applyRelicModifiersToDelta(key: normKey, delta: rawVal)
            if finalDv != 0 {
                appliedDelta[normKey] = (appliedDelta[normKey] ?? 0) + finalDv
                state.stats[normKey] = min(max((state.stats[normKey] ?? 0) + finalDv, 0), 100)
            }
        }
        applyShadowDelta(branch.shadowDelta)
        var addedFlags: [String] = []
        if !branch.addFlag.isEmpty {
            if !state.flags.contains(branch.addFlag) { addedFlags.append(branch.addFlag) }
            state.flags.insert(branch.addFlag)
        }
        if !branch.grantRelic.isEmpty {
            grantRelic(branch.grantRelic)
        }
        state.history.append(
            DecisionLogEntry(
                age: state.age,
                week: state.week,
                stage: state.stage,
                title: branch.logText,
                category: "dream",
                isHeavy: false,
                isEcho: false,
                isDream: true,
                delta: appliedDelta,
                qualityDelta: 0,
                weightDeltaKg: 0,
                setFlags: addedFlags,
                consequenceNote: branch.logText
            )
        )
        state.activeDream = nil
        dreamMix = 0.0
        if state.statValue(.health) <= 0 {
            finishLife(causeCode: "health_zero", causeText: "Истощение после тяжёлых снов")
            return
        }
        generateAndStoreWeekChoices()
        saveState()
    }

    func selectCrisisBranch(isLeft: Bool) {
        guard !isTransitioning && !state.isGameOver, let crisis = state.activeCrisis else { return }
        let chosen = isLeft ? crisis.left : crisis.right
        let rejected = isLeft ? crisis.right : crisis.left
        isTransitioning = true
        selectedChoiceID = chosen.id
        rejectedChoiceID = rejected.id
        withAnimation(.easeOut(duration: 0.20)) {
            showGhostLabel = true
        }
        impactHeavy.impactOccurred()
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 750_000_000)
            guard let self = self else { return }
            self.showGhostLabel = false
            self.applyCrisisBranch(crisis: crisis, isLeft: isLeft)
            self.selectedChoiceID = nil
            self.rejectedChoiceID = nil
            self.isTransitioning = false
        }
    }

    private func applyCrisisBranch(crisis: CrisisEvent, isLeft: Bool) {
        let chosen = isLeft ? crisis.left : crisis.right
        let rejected = isLeft ? crisis.right : crisis.left
        let effSum = rejected.effects.values.reduce(0) { $0 + abs($1) }
        state.missedTurns.append(
            MissedTurnRecord(
                age: state.age,
                chosenTitle: chosen.title,
                missedID: rejected.id,
                missedTitle: rejected.title,
                altOutcome: rejected.altOutcome,
                priority: 3,
                effectSum: effSum
            )
        )

        var appliedDelta: [String: Int] = [:]
        for (rawKey, rawVal) in chosen.effects where rawVal != 0 {
            let normKey = normalizeStatKey(rawKey)
            let finalDv = applyRelicModifiersToDelta(key: normKey, delta: rawVal)
            if finalDv != 0 {
                appliedDelta[normKey] = (appliedDelta[normKey] ?? 0) + finalDv
                state.stats[normKey] = min(max((state.stats[normKey] ?? 0) + finalDv, 0), 100)
            }
        }
        applyShadowDelta(chosen.shadowDelta)
        var addedFlags: [String] = []
        for fl in chosen.addFlags where !fl.isEmpty {
            if !state.flags.contains(fl) { addedFlags.append(fl) }
            state.flags.insert(fl)
        }
        if !chosen.grantRelic.isEmpty {
            grantRelic(chosen.grantRelic)
        }
        state.history.append(
            DecisionLogEntry(
                age: state.age,
                week: state.week,
                stage: state.stage,
                title: "Кризис: \(chosen.title)",
                category: "crisis",
                isHeavy: true,
                isEcho: false,
                delta: appliedDelta,
                qualityDelta: 0,
                weightDeltaKg: 0,
                setFlags: addedFlags,
                consequenceNote: chosen.logNote
            )
        )
        showDeltaToast(delta: appliedDelta, weightDeltaKg: 0, qualityDelta: 0)
        state.activeCrisis = nil
        if state.statValue(.health) <= 0 {
            finishLife(causeCode: "health_zero", causeText: "Последствия кризиса: \(crisis.title)")
            return
        }
        if let pending = state.pendingDream {
            state.activeDream = pending
            state.pendingDream = nil
            withAnimation(.easeInOut(duration: 0.35)) {
                dreamMix = 1.0
            }
        } else {
            generateAndStoreWeekChoices()
        }
        saveState()
    }

    func resolveRelicOverflow(slotIndex: Int) {
        guard !state.pendingRelicID.isEmpty else { return }
        if slotIndex >= 0 && slotIndex < state.equippedRelics.count {
            let newID = state.pendingRelicID
            state.equippedRelics[slotIndex] = EquippedRelic(
                id: newID,
                inherited: false,
                parentGeneration: state.generation,
                parentDeathAge: 0
            )
            syncRelicBonusToNutrition()
            recomputeNutritionMetrics(&state.nutrition)
            if let def = relicsCatalog[newID] {
                showStatusToast("Реликвия: \(def.name)")
            }
        }
        state.pendingRelicID = ""
        saveState()
        impactLight.impactOccurred()
    }

    func skipUntilEvent(maxWeeks: Int = 52) {
        guard !isTransitioning && !state.isGameOver && activeEcho == nil && state.activeDream == nil && state.activeCrisis == nil && state.pendingRelicID.isEmpty else { return }
        if state.isFastMode {
            showStatusToast("Перемотка доступна только в обычном режиме")
            return
        }

        var skipped = 0
        var reason = "пропущен год без событий"
        var didStageChangeDuringSkip = false
        lastUnlockedAchievementTitle = nil

        for _ in 0..<max(1, maxWeeks) {
            if currentWeekPool.isEmpty {
                currentWeekPool = buildWeekPool()
                state.currentWeekPoolIDs = currentWeekPool.map { $0.id }
            }
            guard let calm = pickCalmAutoChoice() else {
                reason = "нет подходящих событий"
                break
            }
            let stepRes = resolveStep(choice: calm, yearlyStep: false, silent: true)
            skipped += 1
            if stepRes.ended {
                reason = "финал жизни"
                showStatusToast("Пропущено \(skipped) нед. · Стоп: \(reason)")
                return
            }
            if stepRes.firedCrisis {
                reason = "кризис"
                triggerCrisisFeedback()
                break
            }
            if stepRes.firedDream {
                reason = "сон"
                withAnimation(.easeInOut(duration: 0.35)) { dreamMix = 1.0 }
                break
            }
            if !state.pendingRelicID.isEmpty {
                reason = "переполнение реликвий"
                break
            }
            if stepRes.firedEcho != nil {
                reason = "сработало Эхо"
                break
            }
            if stepRes.stageChanged {
                didStageChangeDuringSkip = true
                reason = "новый этап: \(state.stage.title)"
                break
            }
            if let critStat = findCriticalStat() {
                reason = "критический параметр (\(critStat.label))"
                break
            }
            if currentChoices.contains(where: { $0.isFood }) {
                reason = "выбор питания"
                break
            }
            if currentChoices.contains(where: { $0.isImportant }) {
                reason = "важное событие"
                break
            }
        }

        state.history.append(
            DecisionLogEntry(
                age: state.age,
                week: state.week,
                stage: state.stage,
                title: "Перемотка: +\(skipped) нед. (\(reason))",
                category: "daily",
                isHeavy: false,
                isEcho: false,
                delta: [:],
                qualityDelta: 0,
                weightDeltaKg: 0,
                setFlags: [],
                consequenceNote: "Пропущено \(skipped) нед. Остановка: \(reason)."
            )
        )

        if didStageChangeDuringSkip {
            impactMedium.impactOccurred()
            showStageBanner("\(state.stage.title) · \(state.age) лет")
        }
        let skipSummary = skipped > 0
            ? "Пропущено \(skipped) нед. · Стоп: \(reason)"
            : "Остановка: \(reason)"
        if let achTitle = lastUnlockedAchievementTitle {
            showStatusToast("Достижение: \(achTitle) · \(skipSummary)")
            lastUnlockedAchievementTitle = nil
        } else {
            showStatusToast(skipSummary)
        }
        saveState()
        impactLight.impactOccurred()
    }

    func dismissEcho() {
        impactLight.impactOccurred()
        if !pendingEchoAlerts.isEmpty {
            activeEcho = pendingEchoAlerts.removeFirst()
        } else {
            activeEcho = nil
        }
    }

    // MARK: - Step Resolution (Normal Weekly & Fast Yearly Modes)

    private func resolveStep(choice: WeekChoice, yearlyStep: Bool, silent: Bool) -> StepResult {
        guard !state.isGameOver else {
            return StepResult(ended: true, stageChanged: false, firedEcho: nil, firedCrisis: false, firedDream: false)
        }

        var appliedDelta: [String: Int] = [:]
        let mult = yearlyStep ? 2.2 : 1.0
        for key in StatKey.allCases {
            var rawDelta = choice.effects[key.rawValue] ?? 0
            if yearlyStep && rawDelta != 0 {
                let scaled = Int((Double(rawDelta) * mult).rounded())
                rawDelta = min(max(scaled, min(-28, rawDelta)), max(28, rawDelta))
            }
            var finalDelta = rawDelta > 0
                ? scalePositiveEffect(rawDelta, category: choice.category, modifier: state.nutrition.successModifier)
                : rawDelta
            finalDelta = applyRelicModifiersToDelta(key: key.rawValue, delta: finalDelta)
            if finalDelta != 0 {
                appliedDelta[key.rawValue] = finalDelta
                let clamped = min(max((state.stats[key.rawValue] ?? 0) + finalDelta, 0), 100)
                state.stats[key.rawValue] = clamped
            }
        }

        applyShadowDelta(choice.shadowDelta)
        if !choice.grantRelic.isEmpty && !silent {
            grantRelic(choice.grantRelic)
        }

        var newlyAddedFlags: [String] = []
        for fl in choice.addFlags where !fl.isEmpty {
            if !state.flags.contains(fl) {
                newlyAddedFlags.append(fl)
            }
            state.flags.insert(fl)
        }
        for fl in choice.removeFlags where !fl.isEmpty {
            state.flags.remove(fl)
        }

        let nutResult = yearlyStep
            ? applyNutritionYear(age: state.age, totalWeeks: state.totalWeeks, delta: choice.nutrition)
            : applyNutritionWeek(
                age: state.age,
                totalWeeks: state.totalWeeks,
                weeksPerYear: AppConstants.normalWeeksPerYear,
                delta: choice.nutrition
            )

        let passive = passiveHealthMindDelta(age: state.age, nutrition: state.nutrition)
        let passiveMult = yearlyStep ? 2 : 1
        let passiveH = passive.health * passiveMult
        if passiveH != 0 {
            let nextH = min(max((state.stats[StatKey.health.rawValue] ?? 0) + passiveH, 0), 100)
            state.stats[StatKey.health.rawValue] = nextH
            appliedDelta[StatKey.health.rawValue] = (appliedDelta[StatKey.health.rawValue] ?? 0) + passiveH
        }
        let passiveM = passive.mind * passiveMult
        if passiveM != 0 {
            let nextM = min(max((state.stats[StatKey.mind.rawValue] ?? 0) + passiveM, 0), 100)
            state.stats[StatKey.mind.rawValue] = nextM
            appliedDelta[StatKey.mind.rawValue] = (appliedDelta[StatKey.mind.rawValue] ?? 0) + passiveM
        }

        if let echoTemplate = choice.echo {
            scheduleEcho(echoTemplate, currentTotalWeeks: state.totalWeeks, sourceTitle: choice.title)
        }
        if let nutEcho = nutResult.echo {
            scheduleEcho(nutEcho, currentTotalWeeks: state.totalWeeks, sourceTitle: "Питание")
        }

        if !silent {
            state.history.append(
                DecisionLogEntry(
                    age: state.age,
                    week: state.week,
                    stage: state.stage,
                    title: yearlyStep ? "Год \(state.age): \(choice.title)" : choice.title,
                    category: choice.category,
                    isHeavy: choice.isHeavy,
                    isEcho: false,
                    delta: appliedDelta,
                    qualityDelta: nutResult.qualityDelta,
                    weightDeltaKg: nutResult.weightDeltaKg,
                    setFlags: newlyAddedFlags,
                    consequenceNote: choice.logNote
                )
            )
            showDeltaToast(
                delta: appliedDelta,
                weightDeltaKg: nutResult.weightDeltaKg,
                qualityDelta: nutResult.qualityDelta,
                heightDeltaCm: nutResult.heightDeltaCm
            )
        }

        // 1. Instant death when health <= 0
        if state.statValue(.health) <= 0 {
            finishLife(causeCode: "health_zero", causeText: "Истощение здоровья и накопленная нагрузка")
            return StepResult(ended: true, stageChanged: false, firedEcho: nil, firedCrisis: false, firedDream: false)
        }

        // 2. Fatal risk roll
        let fatalP = min(max(choice.fatalChance * (yearlyStep ? 1.8 : 1.0), 0.0), 0.45)
        if choice.fatalChance > 0.0 && Double.random(in: 0.0..<1.0) < fatalP {
            let reason = choice.fatalReason.isEmpty ? "Роковой исход опасного решения" : choice.fatalReason
            finishLife(causeCode: "fatal", causeText: reason)
            return StepResult(ended: true, stageChanged: false, firedEcho: nil, firedCrisis: false, firedDream: false)
        }

        // 3. Advance clock (Normal: +1 week / 52 per year; Fast: +1 year / +52 weeks)
        let prevStage = state.stage
        let prevAge = state.age
        if yearlyStep {
            state.totalWeeks += AppConstants.normalWeeksPerYear
            state.age += 1
            state.week = 1
        } else {
            state.totalWeeks += 1
            state.week += 1
            if state.week > AppConstants.normalWeeksPerYear {
                state.week = 1
                state.age += 1
            }
        }
        state.stage = LifeStage.forAge(state.age)

        var firedCrisis = false
        var firedDream = false
        let yearRolled = state.age != prevAge
        if yearRolled {
            if state.nutrition.nutritionQuality > 80.0 {
                state.highNutritionYearsStreak += 1
            } else {
                state.highNutritionYearsStreak = 0
            }
            recordYearlyPoint()

            if let crisis = checkYearlyCrisis(age: state.age) {
                state.activeCrisis = crisis
                firedCrisis = true
                if !silent {
                    triggerCrisisFeedback()
                }
            }
            if let dream = checkDreamTrigger(prevAge: prevAge, newAge: state.age) {
                if firedCrisis {
                    state.pendingDream = dream
                } else {
                    state.activeDream = dream
                    firedDream = true
                    if !silent {
                        withAnimation(.easeInOut(duration: 0.35)) { dreamMix = 1.0 }
                    }
                }
            }
        }

        checkLiveAchievements()

        // 4. Old-age mortality check (65+ rising chance, hard cap 95)
        if state.age >= 65 {
            if state.age >= AppConstants.hardCapAge {
                finishLife(causeCode: "old_age", causeText: "Предел возраста (\(state.age) лет)")
                return StepResult(ended: true, stageChanged: false, firedEcho: nil, firedCrisis: false, firedDream: false)
            }
            let healthFactor = min(max((100.0 - Double(state.statValue(.health))) / 100.0, 0.15), 1.0)
            let baseAnnual = 0.015 + max(0.0, Double(state.age - 65)) * 0.0085
            let prob = yearlyStep
                ? (baseAnnual * healthFactor)
                : ((baseAnnual * healthFactor) / Double(AppConstants.normalWeeksPerYear))
            if Double.random(in: 0.0..<1.0) < prob {
                finishLife(causeCode: "old_age", causeText: "Естественная старость (\(state.age) лет)")
                return StepResult(ended: true, stageChanged: false, firedEcho: nil, firedCrisis: false, firedDream: false)
            }
        }

        // 5. Pop due echoes (all matured in fast yearly mode, single in normal mode)
        var firedEchoes: [ScheduledEcho] = []
        if yearlyStep {
            firedEchoes = popAllDueEchoes(at: state.totalWeeks)
        } else if let oneEcho = popDueEcho(at: state.totalWeeks) {
            firedEchoes.append(oneEcho)
        }

        var lastFiredEcho: ScheduledEcho? = nil
        for fe in firedEchoes {
            let endedFromEcho = applyEcho(fe)
            lastFiredEcho = fe
            if endedFromEcho {
                return StepResult(ended: true, stageChanged: false, firedEcho: lastFiredEcho, firedCrisis: false, firedDream: false)
            }
        }

        let didStageChange = state.stage != prevStage
        if didStageChange && !silent {
            impactMedium.impactOccurred()
            showStageBanner("\(state.stage.title) · \(state.age) лет")
        }

        generateAndStoreWeekChoices()
        if !silent {
            saveState()
        }
        return StepResult(ended: false, stageChanged: didStageChange, firedEcho: lastFiredEcho, firedCrisis: firedCrisis, firedDream: firedDream)
    }

    private func findCriticalStat() -> StatKey? {
        for sk in StatKey.allCases {
            if state.statValue(sk) < 20 {
                return sk
            }
        }
        return nil
    }

    private func resetTransientUIState() {
        showEnding = false
        showHistory = false
        showGallery = false
        showPause = false
        activeTooltip = nil
        activeEcho = nil
        pendingEchoAlerts.removeAll()
        lastDeltaText = nil
        statusToastText = nil
        stageBannerText = nil
        selectedChoiceID = nil
        rejectedChoiceID = nil
        showGhostLabel = false
        crisisShakeOffset = .zero
        dreamMix = 0.0
        isTransitioning = false
        lastUnlockedAchievementTitle = nil
        deltaTask?.cancel()
        stageTask?.cancel()
        statusTask?.cancel()
    }

    // MARK: - v1.5.0 Helpers (Missed Turns, Shadow/Dreams, Relics, Crises)

    private func normalizeStatKey(_ raw: String) -> String {
        switch raw {
        case "reputation", "integrity": return StatKey.morality.rawValue
        case "wealth": return StatKey.money.rawValue
        default: return raw
        }
    }

    private func applyShadowDelta(_ delta: Double) {
        let adjusted = delta > 0 ? delta * relicShadowGainMult : delta
        state.shadowScore = min(max(state.shadowScore + adjusted, 0.0), 100.0)
    }

    private func applyRelicModifiersToDelta(key: String, delta: Int) -> Int {
        if key == StatKey.mind.rawValue && delta < 0 {
            let scaled = Int((Double(delta) * relicMindLossMult).rounded())
            return min(-1, scaled)
        }
        return delta
    }

    private func syncRelicBonusToNutrition() {
        state.nutrition.relicSuccessBonus = totalRelicSuccessBonus
    }

    private func grantRelic(_ relicID: String) {
        guard relicsCatalog[relicID] != nil else { return }
        if state.equippedRelics.contains(where: { $0.id == relicID }) || state.pendingRelicID == relicID {
            return
        }
        if state.equippedRelics.count < AppConstants.maxRelicSlots {
            state.equippedRelics.append(
                EquippedRelic(id: relicID, inherited: false, parentGeneration: state.generation, parentDeathAge: 0)
            )
            syncRelicBonusToNutrition()
            recomputeNutritionMetrics(&state.nutrition)
            if let def = relicsCatalog[relicID] {
                showStatusToast("Реликвия: \(def.name)")
            }
        } else {
            state.pendingRelicID = relicID
        }
    }

    private func recordMissedTurn(chosenTitle: String, rejected: WeekChoice) {
        let effectSum = rejected.effects.values.reduce(0) { $0 + abs($1) }
        let priority: Int
        if rejected.category == "crisis" {
            priority = 3
        } else if rejected.important || rejected.weight >= 1.5 {
            priority = 2
        } else if effectSum >= AppConstants.heavyStatsThreshold {
            priority = 1
        } else {
            return
        }
        state.missedTurns.append(
            MissedTurnRecord(
                age: state.age,
                chosenTitle: chosenTitle,
                missedID: rejected.id,
                missedTitle: rejected.title,
                altOutcome: rejected.altOutcome,
                priority: priority,
                effectSum: effectSum
            )
        )
    }

    private func checkDreamTrigger(prevAge: Int, newAge: Int) -> DreamEvent? {
        guard newAge > prevAge, newAge - state.lastDreamAge >= AppConstants.dreamCooldownYears else { return nil }
        var shouldTrigger = false
        for m in AppConstants.dreamMilestoneAges where prevAge < m && newAge >= m && !state.triggeredDreamMilestones.contains(m) {
            state.triggeredDreamMilestones.append(m)
            shouldTrigger = true
            break
        }
        if !shouldTrigger && state.shadowScore >= AppConstants.shadowTriggerMin && newAge >= 5 && newAge % 5 == 0 {
            shouldTrigger = Double.random(in: 0.0..<1.0) < AppConstants.shadowTriggerChance
        }
        guard shouldTrigger else { return nil }

        let seen = Set(state.seenDreamIDs)
        let eligible = dreams.filter {
            !seen.contains($0.id) && newAge >= $0.minAge && newAge <= $0.maxAge && state.shadowScore >= $0.minShadow
        }
        guard !eligible.isEmpty else { return nil }
        let shadowPreferred = eligible.filter { $0.minShadow > 0.0 }
        let pool = (state.shadowScore >= AppConstants.shadowTriggerMin && !shadowPreferred.isEmpty) ? shadowPreferred : eligible
        guard let picked = pool.randomElement() else { return nil }
        state.seenDreamIDs.append(picked.id)
        state.lastDreamAge = newAge
        return picked
    }

    private func checkYearlyCrisis(age: Int) -> CrisisEvent? {
        guard age - state.lastCrisisAge >= AppConstants.crisisCooldownYears else { return nil }
        guard Double.random(in: 0.0..<1.0) < AppConstants.crisisAnnualChance else { return nil }
        let seen = Set(state.seenCrisisIDs)
        let eligible = crises.filter { !seen.contains($0.id) && age >= $0.minAge && age <= $0.maxAge }
        let pool: [CrisisEvent]
        if age <= 6 {
            pool = eligible.filter { $0.scope == "family" }
        } else {
            let personal = eligible.filter { $0.scope == "personal" }
            pool = personal.isEmpty ? eligible : personal
        }
        guard let picked = pool.randomElement() else { return nil }
        state.seenCrisisIDs.append(picked.id)
        state.lastCrisisAge = age
        return picked
    }

    private func triggerCrisisFeedback() {
        impactHeavy.impactOccurred()
        AudioServicesPlaySystemSound(1520)
        Task { @MainActor [weak self] in
            for _ in 0..<6 {
                guard let self = self else { return }
                self.crisisShakeOffset = CGSize(
                    width: CGFloat.random(in: -5.0...5.0),
                    height: CGFloat.random(in: -5.0...5.0)
                )
                try? await Task.sleep(nanoseconds: 50_000_000)
            }
            self?.crisisShakeOffset = .zero
        }
    }

    // MARK: - Two-Stage Week Generator (10 in Memory -> 2 Contrasting on Screen)

    private func restoreOrGenerateChoices() {
        var seenPool = Set<String>()
        var restoredPool: [WeekChoice] = []
        for cid in state.currentWeekPoolIDs where !seenPool.contains(cid) {
            if let item = choicesByID[cid] {
                restoredPool.append(item)
                seenPool.insert(cid)
            }
        }

        var seenPair = Set<String>()
        var restoredPair: [WeekChoice] = []
        for cid in state.currentChoiceIDs where !seenPair.contains(cid) {
            if let item = choicesByID[cid] {
                restoredPair.append(item)
                seenPair.insert(cid)
            }
        }

        if restoredPair.count == AppConstants.choicesPerWeek {
            currentChoices = restoredPair
            if restoredPool.count >= AppConstants.bufferPoolSize {
                currentWeekPool = restoredPool
            } else {
                currentWeekPool = buildWeekPool()
                state.currentWeekPoolIDs = currentWeekPool.map { $0.id }
            }
        } else {
            generateAndStoreWeekChoices()
        }
    }

    private func generateAndStoreWeekChoices() {
        let pool = buildWeekPool()
        let pair = pickVisiblePair(from: pool)

        let sawFood = pair.contains { $0.isFood }
        state.weeksSinceFood = sawFood ? 0 : (state.weeksSinceFood + 1)

        currentWeekPool = pool
        currentChoices = pair
        state.currentWeekPoolIDs = pool.map { $0.id }
        let ids = pair.map { $0.id }
        state.currentChoiceIDs = ids
        state.lastWeekIDs = ids
        state.recentChoiceIDs.append(contentsOf: ids)
        while state.recentChoiceIDs.count > AppConstants.recentChoiceMemory {
            state.recentChoiceIDs.removeFirst()
        }
    }

    private func buildWeekPool() -> [WeekChoice] {
        var pool: [WeekChoice] = []
        var pickedIDs = Set<String>()
        let recentSet = Set(state.recentChoiceIDs)
        let lastSet = Set(state.lastWeekIDs)

        let stagePool = choicesByStage[state.stage] ?? []
        let eligible = stagePool.filter { isEligible($0) }
        let eligibleFood = eligible.filter { $0.isFood }

        // Keep 2-3 food choices in the 10-card memory buffer when available.
        let foodTarget = min(eligibleFood.count, state.nutrition.nutritionQuality < 45.0 ? 3 : 2)
        let foodExcludeTiers: [Set<String>] = [recentSet, lastSet, []]
        for exclude in foodExcludeTiers {
            let foodCount = pool.filter { $0.isFood }.count
            if foodCount >= foodTarget { break }
            let cands = filterPool(eligibleFood, exclude: exclude, pickedIDs: pickedIDs)
            fillWeighted(candidates: cands, target: &pool, pickedIDs: &pickedIDs, needed: foodTarget - foodCount)
        }

        // Fill remaining slots up to bufferPoolSize (10) from eligible -> stage -> full DB.
        let fillTiers: [[WeekChoice]] = [
            filterPool(eligible, exclude: recentSet, pickedIDs: pickedIDs),
            filterPool(eligible, exclude: lastSet, pickedIDs: pickedIDs),
            filterPool(eligible, exclude: [], pickedIDs: pickedIDs),
            filterPool(stagePool, exclude: [], pickedIDs: pickedIDs),
            filterPool(allChoices, exclude: [], pickedIDs: pickedIDs),
        ]
        for rawTier in fillTiers {
            if pool.count >= AppConstants.bufferPoolSize { break }
            let cands = rawTier.filter { !pickedIDs.contains($0.id) }
            fillWeighted(candidates: cands, target: &pool, pickedIDs: &pickedIDs, needed: AppConstants.bufferPoolSize - pool.count)
        }

        // Final safety guard to guarantee exact 10 unique choices when DB has enough cards.
        if pool.count < AppConstants.bufferPoolSize {
            for item in allChoices {
                if pool.count >= AppConstants.bufferPoolSize { break }
                if !pickedIDs.contains(item.id) {
                    pool.append(item)
                    pickedIDs.insert(item.id)
                }
            }
        }

        return pool
    }

    private func pickVisiblePair(from pool: [WeekChoice]) -> [WeekChoice] {
        var pair: [WeekChoice] = []
        guard !pool.isEmpty else { return pair }

        var pickedIDs = Set<String>()
        let recentSet = Set(state.recentChoiceIDs)
        let poolFood = pool.filter { $0.isFood }

        // Food appears roughly every 2-3 weeks in normal mode, or slightly more often in fast yearly mode.
        var needFoodSlot = false
        if !poolFood.isEmpty {
            if state.isFastMode && state.weeksSinceFood >= 1 {
                needFoodSlot = true
            } else if state.weeksSinceFood >= 2 {
                needFoodSlot = true
            } else if state.nutrition.nutritionQuality < 40.0 && state.weeksSinceFood >= 1 {
                needFoodSlot = true
            } else if state.weeksSinceFood == 1 && Double.random(in: 0.0..<1.0) < 0.35 {
                needFoodSlot = true
            }
        }

        // Prioritize recentChoiceIDs exclusion strictly ahead of food/contrast relaxation.
        if needFoodSlot {
            if let foodFirst = pickFromTiers([
                filterPool(poolFood, exclude: recentSet, pickedIDs: pickedIDs),
                filterPool(pool, exclude: recentSet, pickedIDs: pickedIDs),
                filterPool(poolFood, exclude: [], pickedIDs: pickedIDs),
            ]) {
                pair.append(foodFirst)
                pickedIDs.insert(foodFirst.id)
            }
        }

        if pair.isEmpty {
            if let firstChoice = pickFromTiers([
                filterPool(pool, exclude: recentSet, pickedIDs: pickedIDs),
                filterPool(pool, exclude: [], pickedIDs: pickedIDs),
            ]) {
                pair.append(firstChoice)
                pickedIDs.insert(firstChoice.id)
            }
        }

        let wantContrast = state.isFastMode || (Double.random(in: 0.0..<1.0) < AppConstants.contrastChance)
        var secondTiers: [[WeekChoice]] = []
        if wantContrast, let anchor = pair.first {
            secondTiers.append(filterContrast(pool, exclude: recentSet, pickedIDs: pickedIDs, anchor: anchor, strictGroup: true))
            secondTiers.append(filterContrast(pool, exclude: recentSet, pickedIDs: pickedIDs, anchor: anchor, strictGroup: false))
        }
        secondTiers.append(filterPool(pool, exclude: recentSet, pickedIDs: pickedIDs))
        if wantContrast, let anchor = pair.first {
            secondTiers.append(filterContrast(pool, exclude: [], pickedIDs: pickedIDs, anchor: anchor, strictGroup: true))
            secondTiers.append(filterContrast(pool, exclude: [], pickedIDs: pickedIDs, anchor: anchor, strictGroup: false))
        }
        secondTiers.append(filterPool(pool, exclude: [], pickedIDs: pickedIDs))

        if let secondChoice = pickFromTiers(secondTiers) {
            pair.append(secondChoice)
            pickedIDs.insert(secondChoice.id)
        }

        if pair.count == AppConstants.choicesPerWeek && Bool.random() {
            pair.swapAt(0, 1)
        }

        return pair
    }

    private func pickCalmAutoChoice() -> WeekChoice? {
        var safeCalm: [WeekChoice] = []
        var safeAny: [WeekChoice] = []
        for item in currentWeekPool {
            if item.fatalChance > 0.0 { continue }
            if !item.isHeavy && !item.isFood && !item.hasEcho {
                safeCalm.append(item)
            }
            if !item.hasEcho {
                safeAny.append(item)
            }
        }
        if let calm = safeCalm.randomElement() {
            return calm
        }
        if let any = safeAny.randomElement() {
            return any
        }
        return currentChoices.first
    }

    private func filterPool(
        _ pool: [WeekChoice],
        exclude: Set<String>,
        pickedIDs: Set<String>
    ) -> [WeekChoice] {
        pool.filter { !pickedIDs.contains($0.id) && !exclude.contains($0.id) }
    }

    private func filterContrast(
        _ pool: [WeekChoice],
        exclude: Set<String>,
        pickedIDs: Set<String>,
        anchor: WeekChoice,
        strictGroup: Bool
    ) -> [WeekChoice] {
        pool.filter { item in
            guard !pickedIDs.contains(item.id) && !exclude.contains(item.id) else { return false }
            return strictGroup ? (item.contrastGroup != anchor.contrastGroup) : (item.category != anchor.category)
        }
    }

    private func fillWeighted(
        candidates: [WeekChoice],
        target: inout [WeekChoice],
        pickedIDs: inout Set<String>,
        needed: Int
    ) {
        guard needed > 0 && !candidates.isEmpty else { return }
        var local = candidates
        var added = 0
        while added < needed && !local.isEmpty {
            guard let chosen = weightedPick(from: local) else { break }
            local.removeAll { $0.id == chosen.id }
            if pickedIDs.contains(chosen.id) { continue }
            target.append(chosen)
            pickedIDs.insert(chosen.id)
            added += 1
        }
    }

    private func isEligible(_ item: WeekChoice) -> Bool {
        if state.age < item.minAge || state.age > item.maxAge { return false }
        for fl in item.requiredFlags where !state.flags.contains(fl) { return false }
        for fl in item.forbidFlags where state.flags.contains(fl) { return false }
        for (sk, rule) in item.requiredStats {
            let v = state.stats[sk] ?? 0
            if let minV = rule.min, v < minV { return false }
            if let maxV = rule.max, v > maxV { return false }
        }
        return true
    }

    private func itemWeight(_ item: WeekChoice) -> Double {
        var w = max(0.1, item.weight)
        if state.statValue(.health) < 35 && item.category == "health" { w *= 1.8 }
        if state.statValue(.mind) < 35 && item.category == "mind" { w *= 1.6 }
        if state.statValue(.money) < 25 && item.category == "money" { w *= 1.7 }
        if state.statValue(.bonds) < 35 && (item.category == "family" || item.category == "social") { w *= 1.5 }
        if state.nutrition.nutritionQuality < 40.0 && item.isFood { w *= 1.7 }
        return w
    }

    private func weightedPick(from candidates: [WeekChoice]) -> WeekChoice? {
        guard !candidates.isEmpty else { return nil }
        let totalW = candidates.reduce(0.0) { $0 + itemWeight($1) }
        let roll = Double.random(in: 0.0..<max(totalW, 0.0001))
        var acc = 0.0
        for item in candidates {
            acc += itemWeight(item)
            if roll <= acc {
                return item
            }
        }
        return candidates.last
    }

    private func pickFromTiers(_ tiers: [[WeekChoice]]) -> WeekChoice? {
        for candidates in tiers where !candidates.isEmpty {
            return weightedPick(from: candidates)
        }
        return nil
    }

    // MARK: - Delayed Echoes

    private func scheduleEcho(_ template: EchoTemplate, currentTotalWeeks: Int, sourceTitle: String) {
        let minDelay = max(4, template.delayMinWeeks)
        let maxDelay = max(minDelay, min(50, template.delayMaxWeeks))
        let dueWeek = currentTotalWeeks + Int.random(in: minDelay...maxDelay)
        state.delayedEchoes.append(
            ScheduledEcho(
                dueWeek: dueWeek,
                source: sourceTitle,
                title: template.title,
                logNote: template.logNote,
                effects: template.effects,
                nutrition: template.nutrition,
                addFlags: template.addFlags,
                fatalChance: template.fatalChance,
                fatalReason: template.fatalReason
            )
        )
    }

    private func popDueEcho(at totalWeeks: Int) -> ScheduledEcho? {
        if let idx = state.delayedEchoes.firstIndex(where: { totalWeeks >= $0.dueWeek }) {
            return state.delayedEchoes.remove(at: idx)
        }
        return nil
    }

    private func popAllDueEchoes(at totalWeeks: Int) -> [ScheduledEcho] {
        var due: [ScheduledEcho] = []
        var remaining: [ScheduledEcho] = []
        for entry in state.delayedEchoes {
            if totalWeeks >= entry.dueWeek {
                due.append(entry)
            } else {
                remaining.append(entry)
            }
        }
        state.delayedEchoes = remaining
        return due
    }

    private func applyEcho(_ echo: ScheduledEcho) -> Bool {
        let hasNegative = echo.effects.values.contains { $0 < 0 }
        let softened = hasNegative && relicGoodEchoChanceBonus > 0.0 && Double.random(in: 0.0..<1.0) < relicGoodEchoChanceBonus
        var applied: [String: Int] = [:]
        for key in StatKey.allCases {
            var dv = echo.effects[key.rawValue] ?? 0
            if dv < 0 && softened {
                dv = min(-1, Int((Double(dv) * 0.70).rounded()))
            }
            dv = applyRelicModifiersToDelta(key: key.rawValue, delta: dv)
            if dv != 0 {
                applied[key.rawValue] = dv
                state.stats[key.rawValue] = min(max((state.stats[key.rawValue] ?? 0) + dv, 0), 100)
            }
        }
        let noteText = softened ? "\(echo.logNote) (смягчено реликвией)" : echo.logNote
        if let nutDelta = echo.nutrition {
            _ = applyNutritionWeek(
                age: state.age,
                totalWeeks: state.totalWeeks,
                weeksPerYear: AppConstants.normalWeeksPerYear,
                delta: nutDelta
            )
        }
        var addedFlags: [String] = []
        for fl in echo.addFlags where !fl.isEmpty {
            if !state.flags.contains(fl) { addedFlags.append(fl) }
            state.flags.insert(fl)
        }

        state.echoesSurvivedRun += 1
        state.history.append(
            DecisionLogEntry(
                age: state.age,
                week: state.week,
                stage: state.stage,
                title: "Эхо: \(echo.title)",
                category: "echo",
                isHeavy: true,
                isEcho: true,
                delta: applied,
                qualityDelta: 0,
                weightDeltaKg: 0,
                setFlags: addedFlags,
                consequenceNote: noteText
            )
        )

        impactMedium.impactOccurred()
        let deltaStr = formatDeltaLine(delta: applied, weightDeltaKg: 0, qualityDelta: 0, heightDeltaCm: 0)
        let alert = EchoAlert(title: echo.title, body: noteText, deltasLine: deltaStr)
        if activeEcho == nil {
            activeEcho = alert
        } else {
            pendingEchoAlerts.append(alert)
        }

        if state.statValue(.health) <= 0 {
            finishLife(causeCode: "health_zero", causeText: "Осложнение после старого решения: \(echo.title)")
            return true
        }
        if echo.fatalChance > 0.0 && Double.random(in: 0.0..<1.0) < echo.fatalChance {
            let reason = echo.fatalReason.isEmpty ? echo.title : echo.fatalReason
            finishLife(causeCode: "fatal", causeText: reason)
            return true
        }
        checkLiveAchievements()
        return false
    }

    // MARK: - Nutrition System (Weekly + Yearly Fast Mode)

    private func applyNutritionWeek(
        age: Int,
        totalWeeks: Int,
        weeksPerYear: Int,
        delta: NutritionDelta?
    ) -> (qualityDelta: Double, weightDeltaKg: Double, heightDeltaCm: Double, echo: EchoTemplate?) {
        var nut = state.nutrition
        let prevHeight = nut.heightCm
        let prevWeight = nut.weightKg
        let prevQuality = nut.nutritionQuality

        if let d = delta {
            let score = min(max(nut.nutritionQuality + d.qualityDelta, 0.0), 100.0)
            nut.nutritionHistory.append(score)
        } else {
            let gentle = min(max(nut.nutritionQuality + (58.0 - nut.nutritionQuality) * 0.12, 0.0), 100.0)
            nut.nutritionHistory.append(gentle)
        }

        while nut.nutritionHistory.count > AppConstants.nutritionWindow {
            nut.nutritionHistory.removeFirst()
        }
        let sumQ = nut.nutritionHistory.reduce(0.0, +)
        nut.nutritionQuality = min(max(sumQ / Double(max(1, nut.nutritionHistory.count)), 0.0), 100.0)

        let hBonus = delta?.heightBonusCm ?? 0.0
        let wDelta = delta?.weightDeltaKg ?? 0.0
        let sBonus = delta?.successBonus ?? 0.0

        if age <= nut.growthEndAge {
            if hBonus > 0.0 {
                nut.nutritionHeightBonusCm = min(nut.nutritionHeightBonusCm + hBonus, 6.0)
            } else if hBonus < 0.0 {
                nut.malnutritionPenaltyCm = min(
                    nut.malnutritionPenaltyCm + abs(hBonus) * 1.4,
                    AppConstants.maxMalnutritionPenaltyCm
                )
            }
            if age <= 18 && nut.nutritionQuality < 42.0 {
                let stepPen = weeksPerYear >= 52 ? 0.055 : 0.22
                nut.malnutritionPenaltyCm = min(nut.malnutritionPenaltyCm + stepPen, AppConstants.maxMalnutritionPenaltyCm)
            }
        }

        let targetH = computeTargetHeight(age: age, nut: nut)
        if age >= 65 {
            let shrinkStep = weeksPerYear >= 52 ? 0.008 : 0.032
            nut.elderShrinkCm = min(nut.elderShrinkCm + shrinkStep, AppConstants.maxElderShrinkCm)
            nut.heightCm = max(targetH - nut.elderShrinkCm, 140.0)
        } else {
            let catchup = weeksPerYear < 52 ? 0.35 : 0.14
            nut.heightCm = max(nut.heightCm, nut.heightCm + (targetH - nut.heightCm) * catchup)
            if age >= nut.growthEndAge {
                nut.heightCm = min(max(nut.heightCm, targetH - 0.5), targetH + 0.5)
            }
        }

        let targetW = computeBaselineWeight(age: age, heightCm: nut.heightCm)
        let drift = (targetW - nut.weightKg) * (weeksPerYear >= 52 ? 0.04 : 0.12)
        let foodPush = wDelta * (weeksPerYear >= 52 ? 1.0 : 1.25)
        nut.weightKg = min(max(nut.weightKg + drift + foodPush, 3.0), 160.0)

        if abs(sBonus) > 0.0 {
            nut.successBonusAccum = min(max(nut.successBonusAccum + sBonus * 0.4, -0.18), 0.18)
        } else {
            nut.successBonusAccum += (0.0 - nut.successBonusAccum) * 0.03
        }

        var echoOut: EchoTemplate? = nil
        if nut.nutritionQuality < 35.0 {
            nut.lowNutritionStreak += 1
            if nut.lowNutritionStreak >= 6 && (totalWeeks - nut.lastEchoWeek) >= 18 {
                nut.lastEchoWeek = totalWeeks
                echoOut = buildMalnutritionEcho(age: age)
            }
        } else {
            nut.lowNutritionStreak = max(0, nut.lowNutritionStreak - 1)
        }

        recomputeNutritionMetrics(&nut)
        state.nutrition = nut
        return (nut.nutritionQuality - prevQuality, nut.weightKg - prevWeight, nut.heightCm - prevHeight, echoOut)
    }

    private func applyNutritionYear(
        age: Int,
        totalWeeks: Int,
        delta: NutritionDelta?
    ) -> (qualityDelta: Double, weightDeltaKg: Double, heightDeltaCm: Double, echo: EchoTemplate?) {
        var nut = state.nutrition
        let prevHeight = nut.heightCm
        let prevWeight = nut.weightKg
        let prevQuality = nut.nutritionQuality

        let qDelta = (delta?.qualityDelta ?? 0.0) * 1.4
        let wDelta = (delta?.weightDeltaKg ?? 0.0) * 4.5
        let hBonus = (delta?.heightBonusCm ?? 0.0) * 3.0
        let sBonus = (delta?.successBonus ?? 0.0) * 2.0

        let rawNextScore: Double = delta != nil
            ? (nut.nutritionQuality + qDelta)
            : (nut.nutritionQuality + (58.0 - nut.nutritionQuality) * 0.25)
        let nextScore = min(max(rawNextScore, 0.0), 100.0)
        nut.nutritionHistory.append(nextScore)
        nut.nutritionHistory.append(nextScore)
        while nut.nutritionHistory.count > AppConstants.nutritionWindow {
            nut.nutritionHistory.removeFirst()
        }

        let sumQ = nut.nutritionHistory.reduce(0.0, +)
        nut.nutritionQuality = min(max(sumQ / Double(max(1, nut.nutritionHistory.count)), 0.0), 100.0)

        if age <= nut.growthEndAge {
            if hBonus > 0.0 {
                nut.nutritionHeightBonusCm = min(nut.nutritionHeightBonusCm + hBonus, 6.0)
            } else if hBonus < 0.0 {
                nut.malnutritionPenaltyCm = min(
                    nut.malnutritionPenaltyCm + abs(hBonus) * 1.2,
                    AppConstants.maxMalnutritionPenaltyCm
                )
            }
            if age <= 18 && nut.nutritionQuality < 42.0 {
                nut.malnutritionPenaltyCm = min(nut.malnutritionPenaltyCm + 0.9, AppConstants.maxMalnutritionPenaltyCm)
            }
        }

        let targetH = computeTargetHeight(age: age, nut: nut)
        if age >= 65 {
            nut.elderShrinkCm = min(nut.elderShrinkCm + 0.16, AppConstants.maxElderShrinkCm)
            nut.heightCm = max(targetH - nut.elderShrinkCm, 140.0)
        } else {
            nut.heightCm = max(nut.heightCm, nut.heightCm + (targetH - nut.heightCm) * 0.85)
            if age >= nut.growthEndAge {
                nut.heightCm = min(max(nut.heightCm, targetH - 0.5), targetH + 0.5)
            }
        }

        let targetW = computeBaselineWeight(age: age, heightCm: nut.heightCm)
        let drift = (targetW - nut.weightKg) * 0.45
        nut.weightKg = min(max(nut.weightKg + drift + wDelta, 3.0), 160.0)

        if abs(sBonus) > 0.0 {
            nut.successBonusAccum = min(max(nut.successBonusAccum + sBonus * 0.35, -0.18), 0.18)
        } else {
            nut.successBonusAccum += (0.0 - nut.successBonusAccum) * 0.12
        }

        var echoOut: EchoTemplate? = nil
        if nut.nutritionQuality < 35.0 {
            nut.lowNutritionStreak += 2
            if nut.lowNutritionStreak >= 4 && (totalWeeks - nut.lastEchoWeek) >= 52 {
                nut.lastEchoWeek = totalWeeks
                echoOut = buildMalnutritionEcho(age: age)
            }
        } else {
            nut.lowNutritionStreak = max(0, nut.lowNutritionStreak - 2)
        }

        recomputeNutritionMetrics(&nut)
        state.nutrition = nut
        return (nut.nutritionQuality - prevQuality, nut.weightKg - prevWeight, nut.heightCm - prevHeight, echoOut)
    }

    private func computeTargetHeight(age: Int, nut: NutritionState) -> Double {
        let ageF = Double(min(max(age, 0), nut.growthEndAge))
        let maxH = min(max(nut.geneticPotentialCm + nut.nutritionHeightBonusCm - nut.malnutritionPenaltyCm, 148.0), 194.0)
        var curve: Double
        if ageF <= 2.0 {
            curve = 50.0 + (88.0 - 50.0) * (ageF / 2.0)
        } else if ageF <= 6.0 {
            curve = 88.0 + (118.0 - 88.0) * ((ageF - 2.0) / 4.0)
        } else if ageF <= 12.0 {
            curve = 118.0 + (152.0 - 118.0) * ((ageF - 6.0) / 6.0)
        } else if ageF <= 18.0 {
            curve = 152.0 + ((maxH - 1.5) - 152.0) * ((ageF - 12.0) / 6.0)
        } else {
            curve = (maxH - 1.5) + 1.5 * ((ageF - 18.0) / max(1.0, Double(nut.growthEndAge - 18)))
        }
        if age <= 18 {
            let scale = min(max(ageF / 18.0, 0.08), 1.0)
            curve = max(AppConstants.startHeightCm, curve - nut.malnutritionPenaltyCm * scale * 0.65)
        }
        return curve
    }

    private func computeBaselineWeight(age: Int, heightCm: Double) -> Double {
        let hM = max(0.5, heightCm / 100.0)
        if age <= 2 { return 3.4 + (12.5 - 3.4) * (Double(age) / 2.0) }
        if age <= 6 { return 12.5 + (21.5 - 12.5) * (Double(age - 2) / 4.0) }
        if age <= 12 { return 21.5 + (42.0 - 21.5) * (Double(age - 6) / 6.0) }
        let idealBmi = age < 45 ? 21.8 : 23.0
        return idealBmi * hM * hM
    }

    private func recomputeNutritionMetrics(_ nut: inout NutritionState) {
        let hM = max(0.5, nut.heightCm / 100.0)
        nut.bmi = nut.weightKg / (hM * hM)
        var mod = 1.0 + nut.successBonusAccum + nut.relicSuccessBonus
        if nut.nutritionQuality > 70.0 {
            mod += 0.15
        } else if nut.nutritionQuality < 35.0 {
            mod -= 0.15
        }
        if nut.bmi >= 18.5 && nut.bmi <= 24.9 {
            mod += 0.04
        } else if nut.bmi >= 30.0 || nut.bmi < 16.5 {
            mod -= 0.08
        } else {
            mod -= 0.03
        }
        nut.successModifier = min(max(mod, 0.70), 1.60)
    }

    private func buildMalnutritionEcho(age: Int) -> EchoTemplate {
        if age < 12 {
            return EchoTemplate(
                delayMinWeeks: 6,
                delayMaxWeeks: 18,
                title: "Проблемы с зубами и желудком из-за питания",
                logNote: "Детский рацион дал сбой: лечение зубов и строгая диета.",
                effects: ["health": -8, "money": -6]
            )
        }
        if age < 30 {
            return EchoTemplate(
                delayMinWeeks: 8,
                delayMaxWeeks: 24,
                title: "Обострение гастрита после плохого рациона",
                logNote: "Месяцы перекусов и экономии на еде вылились в боли и обследование.",
                effects: ["health": -10, "mind": -5, "money": -8]
            )
        }
        return EchoTemplate(
            delayMinWeeks: 10,
            delayMaxWeeks: 28,
            title: "Скачки сахара и давления на фоне питания",
            logNote: "Анализы показали последствия долгого дефицита нормальной еды.",
            effects: ["health": -12, "money": -10, "mind": -4]
        )
    }

    private func passiveHealthMindDelta(age: Int, nutrition: NutritionState) -> (health: Int, mind: Int) {
        var dh = 0
        var dm = 0
        if nutrition.nutritionQuality >= 75.0 {
            dh += 1
            dm += 1
        } else if nutrition.nutritionQuality < 32.0 {
            dh -= 2
            dm -= 1
        }
        if age >= 16 {
            if nutrition.bmi >= 32.0 || nutrition.bmi < 16.0 {
                dh -= 2
            } else if nutrition.bmi >= 28.0 {
                dh -= 1
            }
        }
        return (dh, dm)
    }

    private func scalePositiveEffect(_ baseDelta: Int, category: String, modifier: Double) -> Int {
        guard baseDelta > 0 else { return baseDelta }
        if category == "study" || category == "work" || category == "money" || category == "health" {
            return max(1, Int((Double(baseDelta) * modifier).rounded()))
        }
        return baseDelta
    }

    // MARK: - Yearly History Tracking

    private func makeYearlyPoint(for target: GameState) -> YearlyHistoryPoint {
        YearlyHistoryPoint(
            age: target.age,
            health: target.statValue(.health),
            mind: target.statValue(.mind),
            money: target.statValue(.money),
            heightCm: (target.nutrition.heightCm * 10.0).rounded() / 10.0,
            weightKg: (target.nutrition.weightKg * 10.0).rounded() / 10.0
        )
    }

    private func recordYearlyPoint() {
        let point = makeYearlyPoint(for: state)
        if let last = state.yearlyHistory.last, last.age == point.age {
            state.yearlyHistory[state.yearlyHistory.count - 1] = point
        } else {
            state.yearlyHistory.append(point)
        }
    }

    // MARK: - Achievements & Meta Progress (14 Achievements + 16 Endings)

    private func recordGeneration(_ generation: Int) {
        let gen = max(1, generation)
        if gen > meta.maxGeneration {
            meta.maxGeneration = gen
        }
        if gen >= 3 {
            unlockAchievement("dynasty")
        }
        saveMeta()
    }

    private func checkLiveAchievements() {
        if state.highNutritionYearsStreak >= 5 {
            unlockAchievement("iron_regimen")
        }
        if state.nutrition.heightCm >= 184.0 {
            unlockAchievement("giant_height")
        }
        if state.statValue(.money) >= 95 {
            unlockAchievement("tycoon")
        }
        if state.generation >= 3 {
            unlockAchievement("dynasty")
        }
        if state.age >= 90 {
            unlockAchievement("marathon")
        }
        if state.echoesSurvivedRun >= 3 {
            unlockAchievement("echo_survivor")
        }
        if state.flags.contains("married") && state.flags.contains("has_child") && state.statValue(.bonds) >= 75 {
            unlockAchievement("family_circle")
        }
        if state.nutrition.successModifier >= 1.25 {
            unlockAchievement("peak_success")
        }
        if state.age >= 60 {
            unlockAchievement("all_stages")
        }
    }

    private func checkFinaleAchievements() {
        checkLiveAchievements()
        let mor = state.statValue(.morality)
        let shady = state.flags.contains("shady_past") || state.flags.contains("took_shady_loan")
        if mor >= 85 && !shady {
            unlockAchievement("clean_conscience")
        }
        if mor <= 25 || shady {
            unlockAchievement("dark_path")
        }
        if state.isFastMode {
            unlockAchievement("speedrun_fate")
        }
    }

    @discardableResult
    private func unlockAchievement(_ id: String) -> Bool {
        guard !id.isEmpty, meta.unlockedAchievements[id] == nil else { return false }
        meta.unlockedAchievements[id] = AchievementUnlockMeta(
            date: todayString(),
            generation: max(1, state.generation)
        )
        saveMeta()
        if let def = AchievementDef.all.first(where: { $0.id == id }) {
            lastUnlockedAchievementTitle = def.title
            showStatusToast("Достижение: \(def.title)")
        }
        return true
    }

    @discardableResult
    private func unlockEnding(_ endingID: String) -> Bool {
        guard !endingID.isEmpty else { return false }
        let isNew = meta.unlockedEndings[endingID] == nil
        if isNew {
            meta.unlockedEndings[endingID] = EndingUnlockMeta(
                date: todayString(),
                generation: max(1, state.generation),
                age: max(0, state.age)
            )
            if meta.unlockedEndings.count >= 8 {
                unlockAchievement("collector_half")
            }
            if meta.unlockedEndings.count >= 16 {
                unlockAchievement("collector_all")
            }
            saveMeta()
        }
        return isNew
    }

    private func todayString() -> String {
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        let year = comps.year ?? 2026
        let month = comps.month ?? 1
        let day = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    // MARK: - Endings (Exact 16 Parity with Android v1.4.0)

    private func finishLife(causeCode: String, causeText: String) {
        state.deathCause = causeCode
        state.deathCauseText = causeText
        recordYearlyPoint()
        checkFinaleAchievements()
        // Save up to 2 heirloom relics for the next generation (NG+).
        let inherited = state.equippedRelics.prefix(AppConstants.maxInheritedRelics).map { slot in
            EquippedRelic(
                id: slot.id,
                inherited: true,
                parentGeneration: state.generation,
                parentDeathAge: state.age
            )
        }
        meta.lineageRelics = Array(inherited)
        meta.lineageParentGeneration = state.generation
        meta.lineageParentDeathAge = state.age
        saveMeta()

        let endingID = resolveEndingID(causeCode: causeCode)
        state.currentEndingID = endingID
        state.isGameOver = true
        activeEcho = nil
        state.activeDream = nil
        state.pendingDream = nil
        state.activeCrisis = nil
        dreamMix = 0.0
        pendingEchoAlerts.removeAll()
        unlockEnding(endingID)
        saveState()
        impactMedium.impactOccurred()
        showEnding = true
    }

    func resolveEndingID(causeCode: String) -> String {
        let h = state.statValue(.health)
        let mind = state.statValue(.mind)
        let mor = state.statValue(.morality)
        let money = state.statValue(.money)
        let bonds = state.statValue(.bonds)
        let hasShady = state.flags.contains("took_shady_loan") || state.flags.contains("shady_past")
        let hasBiz = state.flags.contains("owns_business") || state.flags.contains("has_career_start")

        if h <= 0 || causeCode == "health_zero" { return "early_death" }
        if causeCode == "fatal" { return "fatal_incident" }
        if state.flags.contains("fixed_old_wrong") && mor >= 55 { return "redemption" }
        if state.age >= 72 && h >= 60 && state.nutrition.nutritionQuality >= 65.0 { return "healthy_longevity" }
        if bonds >= 72 && (state.flags.contains("married") || state.flags.contains("has_child")) { return "family_person" }
        if state.nutrition.successModifier >= 1.15 && mind <= 40 { return "genius_on_edge" }
        if money >= 78 && mor >= 50 && !hasShady && hasBiz { return "self_made" }
        if money >= 78 && (bonds <= 40 || mind <= 38) { return "golden_cage" }
        if money >= 68 && mor <= 38 { return "price_of_ambition" }
        if bonds <= 30 && mor <= 38 { return "outcast" }
        if bonds <= 36 && money >= 40 { return "lone_wolf" }
        if state.flags.contains("burned_out") && h <= 40 { return "burned_out" }
        if mind <= 32 { return "shadow_mind" }
        if mor >= 68 && money >= 30 && money <= 75 && !hasShady { return "honest_worker" }
        if mor >= 74 && money <= 44 { return "clean_hands" }
        return "ordinary_life"
    }

    // MARK: - Tooltips & Floating Banners

    func openStatTooltip(_ key: StatKey) {
        impactLight.impactOccurred()
        let val = state.statValue(key)
        let colorHex: UInt32 = val < 30 ? 0xE43B44 : (val > 70 ? 0x63C74D : 0xE4E8F0)
        let effect: String
        if val < 30 {
            switch key {
            case .health: effect = "Низкое (< 30): высокий риск болезни и досрочной смерти (0 = финал)."
            case .mind: effect = "Низкое (< 30): стресс, усталость и риск тяжёлых исходов."
            case .morality: effect = "Низкое (< 30): трещины в репутации, ведёт к «Изгнаннику» или «Цене амбиций»."
            case .money: effect = "Низкое (< 30): дефицит, чаще выпадают выборы экономии и долгов."
            case .bonds: effect = "Низкое (< 30): изоляция, риск остаться «Одиноким волком»."
            }
        } else if val <= 70 {
            effect = "Среднее (30–70): рабочий баланс без острых перекосов."
        } else {
            effect = "Высокое (> 70): сильная опора, открывает профильные концовки."
        }
        activeTooltip = TooltipContext(
            id: key.rawValue,
            iconSystemName: key.symbolName,
            title: key.label,
            valueText: "\(val) / 100",
            valueColorHex: colorHex,
            subtitle: "\(state.stage.title) · Пок. \(state.generation)",
            descriptionText: key.stageDescription(for: state.stage),
            effectText: effect
        )
    }

    func openNutritionTooltip() {
        impactLight.impactOccurred()
        let nut = state.nutrition
        let colorHex: UInt32 = nut.nutritionQuality < 35.0 ? 0xE43B44 : (nut.nutritionQuality > 70.0 ? 0x63C74D : 0xE4E8F0)
        let qualityText: String
        if nut.nutritionQuality > 70.0 {
            qualityText = "Качественный рацион даёт +15% к успеху и поддерживает рост/иммунитет."
        } else if nut.nutritionQuality < 35.0 {
            qualityText = "Плохое питание (< 35%) даёт −15% к успеху, снижает рост в детстве и вызывает болезни."
        } else {
            qualityText = "Среднее качество (35–70%): тело держится ровно без сильных штрафов и бонусов."
        }
        var growthNote = nut.malnutritionPenaltyCm >= 0.2
            ? String(format: "Потеря роста из-за недоедания: −%.1f см.", nut.malnutritionPenaltyCm)
            : "Рост идёт в пределах потенциала."
        if state.age >= 65 && nut.elderShrinkCm >= 0.1 {
            growthNote = String(format: "Возрастное снижение роста: −%.1f см.", nut.elderShrinkCm)
        }
        activeTooltip = TooltipContext(
            id: "nutrition",
            iconSystemName: "fork.knife",
            title: "Тело и питание",
            valueText: "\(Int(nut.nutritionQuality.rounded()))%",
            valueColorHex: colorHex,
            subtitle: String(format: "Рост: %d см · ИМТ %.1f (%@)", Int(nut.heightCm.rounded()), nut.bmi, nut.bmiLabel(age: state.age)),
            descriptionText: String(format: "Вес: %.1f кг | Множитель успеха: x%.2f. Качество питания — скользящее среднее за 8 недель.", nut.weightKg, nut.successModifier),
            effectText: "\(qualityText) \(growthNote)"
        )
    }

    func openRelicTooltip(_ slot: EquippedRelic) {
        impactLight.impactOccurred()
        guard let def = relicsCatalog[slot.id] else { return }
        let lineage = slot.lineageLine ?? ""
        activeTooltip = TooltipContext(
            id: "relic_\(slot.id)",
            iconSystemName: "sparkles",
            title: def.name,
            valueText: slot.inherited ? "Наследие" : "Реликвия",
            valueColorHex: slot.inherited ? 0xFEAE34 : 0x63C74D,
            subtitle: def.passiveText,
            descriptionText: def.description,
            effectText: lineage,
            relicID: def.id
        )
    }

    private func formatDeltaLine(
        delta: [String: Int],
        weightDeltaKg: Double,
        qualityDelta: Double,
        heightDeltaCm: Double
    ) -> String {
        var parts: [String] = []
        for sk in StatKey.allCases {
            let dv = delta[sk.rawValue] ?? 0
            if dv != 0 {
                parts.append(dv > 0 ? "+\(dv) \(sk.label)" : "\(dv) \(sk.label)")
            }
        }
        if heightDeltaCm >= 0.05 {
            parts.append(String(format: "+%.2f см рост", heightDeltaCm))
        }
        if abs(qualityDelta) >= 0.5 {
            parts.append(String(format: "%@%.0f%% пит.", qualityDelta > 0 ? "+" : "", qualityDelta))
        }
        if abs(weightDeltaKg) >= 0.15 {
            parts.append(String(format: "%@%.1f кг", weightDeltaKg > 0 ? "+" : "", weightDeltaKg))
        }
        return parts.joined(separator: "  ")
    }

    private func showDeltaToast(
        delta: [String: Int],
        weightDeltaKg: Double,
        qualityDelta: Double,
        heightDeltaCm: Double = 0.0
    ) {
        let line = formatDeltaLine(
            delta: delta,
            weightDeltaKg: weightDeltaKg,
            qualityDelta: qualityDelta,
            heightDeltaCm: heightDeltaCm
        )
        guard !line.isEmpty else { return }
        deltaTask?.cancel()
        lastDeltaText = line
        deltaTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_900_000_000)
            guard let self = self, !Task.isCancelled else { return }
            self.lastDeltaText = nil
        }
    }

    private func showStageBanner(_ text: String) {
        stageTask?.cancel()
        stageBannerText = text
        stageTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard let self = self, !Task.isCancelled else { return }
            self.stageBannerText = nil
        }
    }

    private func showStatusToast(_ text: String) {
        guard !text.isEmpty else { return }
        statusTask?.cancel()
        statusToastText = text
        statusTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            guard let self = self, !Task.isCancelled else { return }
            self.statusToastText = nil
        }
    }

    // MARK: - Persistence

    private func saveState() {
        if let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: Self.saveKey)
        }
    }

    private func loadSavedState() -> GameState? {
        if let data = UserDefaults.standard.data(forKey: Self.saveKey),
           let decoded = try? JSONDecoder().decode(GameState.self, from: data) {
            return decoded
        }
        if let legacy = UserDefaults.standard.data(forKey: Self.legacySaveKey14),
           let decoded = try? JSONDecoder().decode(GameState.self, from: legacy) {
            return decoded
        }
        return nil
    }

    private func saveMeta() {
        if let data = try? JSONEncoder().encode(meta) {
            UserDefaults.standard.set(data, forKey: Self.metaKey)
        }
    }

    private func loadMeta() {
        if let data = UserDefaults.standard.data(forKey: Self.metaKey),
           let decoded = try? JSONDecoder().decode(MetaProgressData.self, from: data) {
            meta = decoded
            return
        }
        if let legacy14 = UserDefaults.standard.data(forKey: Self.legacyMetaKey14),
           let decoded = try? JSONDecoder().decode(MetaProgressData.self, from: legacy14) {
            meta = decoded
            saveMeta()
            return
        }

        var migrated = MetaProgressData()
        if let legacyEndings = UserDefaults.standard.array(forKey: Self.legacyMetaKey) as? [String], !legacyEndings.isEmpty {
            let today = todayString()
            for eid in legacyEndings where !eid.isEmpty {
                migrated.unlockedEndings[eid] = EndingUnlockMeta(date: today, generation: 1, age: 0)
            }
            if migrated.unlockedEndings.count >= 8 {
                migrated.unlockedAchievements["collector_half"] = AchievementUnlockMeta(date: today, generation: 1)
            }
            if migrated.unlockedEndings.count >= 16 {
                migrated.unlockedAchievements["collector_all"] = AchievementUnlockMeta(date: today, generation: 1)
            }
            meta = migrated
            saveMeta()
            return
        }

        meta = migrated
    }

    // MARK: - Silent iOS Release Update Checker

    func checkForUpdates() {
        guard let url = URL(string: AppConstants.repoLatestReleaseURL) else { return }
        var req = URLRequest(url: url)
        req.timeoutInterval = 8.0
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("TheCost-iOS/\(AppConstants.version)", forHTTPHeaderField: "User-Agent")

        Task { @MainActor [weak self] in
            guard let (data, response) = try? await URLSession.shared.data(for: req),
                  let self = self,
                  let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let releases = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
                return
            }
            for rel in releases {
                guard let tag = rel["tag_name"] as? String, tag.hasPrefix("ios-v") else { continue }
                let remoteVer = String(tag.dropFirst(5))
                if Self.isNewerVersion(remote: remoteVer, local: AppConstants.version) {
                    let body = (rel["body"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Доступна новая версия игры для iPhone."
                    var dl = (rel["html_url"] as? String) ?? "https://github.com/CilaNim/cena-vybora/releases"
                    if let assets = rel["assets"] as? [[String: Any]] {
                        for asset in assets {
                            if let name = asset["name"] as? String, name.lowercased().hasSuffix(".ipa"),
                               let urlStr = asset["browser_download_url"] as? String {
                                dl = urlStr
                                break
                            }
                        }
                    }
                    self.availableUpdate = UpdateInfo(id: tag, version: remoteVer, changelog: body, downloadURL: dl)
                }
                break
            }
        }
    }

    nonisolated static func isNewerVersion(remote: String, local: String) -> Bool {
        let rParts = remote.split(separator: ".").map { Int($0) ?? 0 }
        let lParts = local.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<3 {
            let rv = i < rParts.count ? rParts[i] : 0
            let lv = i < lParts.count ? lParts[i] : 0
            if rv != lv { return rv > lv }
        }
        return false
    }
}
