// The Cost — Game Engine, Event DB, Week Generator, Nutrition System & Persistence (v1.4.0)

import Foundation
import SwiftUI
import UIKit

@MainActor
final class GameEngine: ObservableObject {
    private static let saveKey = "the_cost_ios_state_v1_4_0"
    private static let metaKey = "the_cost_ios_meta_v1_3_0"

    @Published var state: GameState = GameState()
    @Published var currentChoices: [WeekChoice] = []
    @Published var unlockedEndings: Set<String> = []
    @Published var activeTooltip: TooltipContext? = nil
    @Published var activeEcho: EchoAlert? = nil
    @Published var showHistory: Bool = false
    @Published var showGallery: Bool = false
    @Published var showEnding: Bool = false
    @Published var stageBannerText: String? = nil
    @Published var lastDeltaText: String? = nil
    @Published var selectedChoiceID: String? = nil
    @Published var isTransitioning: Bool = false
    @Published var availableUpdate: UpdateInfo? = nil

    private(set) var choicesByStage: [LifeStage: [WeekChoice]] = [:]
    private(set) var choicesByID: [String: WeekChoice] = [:]
    private(set) var allChoices: [WeekChoice] = []
    private(set) var endingsOrdered: [EndingItem] = []
    private(set) var endingsByID: [String: EndingItem] = [:]

    private let impactLight = UIImpactFeedbackGenerator(style: .light)
    private let impactMedium = UIImpactFeedbackGenerator(style: .medium)
    private var echoTask: Task<Void, Never>? = nil
    private var stageTask: Task<Void, Never>? = nil

    init() {
        impactLight.prepare()
        impactMedium.prepare()
        loadDatabases()
        loadMeta()
        if let saved = loadSavedState() {
            state = saved
            restoreOrGenerateChoices()
            if state.isGameOver && !state.currentEndingID.isEmpty {
                showEnding = true
            }
        } else {
            startNewGame(preservePace: true)
        }
        checkForUpdates()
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
    }

    // MARK: - Game Lifecycle

    func startNewGame(preservePace: Bool = true) {
        let pace = preservePace ? state.paceMode : .fast
        var next = GameState()
        next.paceMode = pace
        next.nutrition.geneticPotentialCm = min(max(AppConstants.defaultGeneticCm + Double.random(in: -4.0...5.0), 168.0), 184.0)
        recomputeNutritionMetrics(&next.nutrition)
        state = next
        showEnding = false
        showHistory = false
        showGallery = false
        activeTooltip = nil
        activeEcho = nil
        lastDeltaText = nil
        selectedChoiceID = nil
        isTransitioning = false
        stageBannerText = nil
        generateAndStoreWeekChoices()
        saveState()
        impactLight.impactOccurred()
    }

    func setPaceMode(_ mode: PaceMode) {
        state.paceMode = mode
        saveMeta()
        saveState()
        impactLight.impactOccurred()
    }

    func selectChoice(_ choice: WeekChoice) {
        guard !isTransitioning && !state.isGameOver && activeEcho == nil else { return }
        isTransitioning = true
        selectedChoiceID = choice.id
        impactLight.impactOccurred()
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 190_000_000)
            guard let self = self else { return }
            self.applyChoice(choice)
            self.selectedChoiceID = nil
            self.isTransitioning = false
        }
    }

    func dismissEcho() {
        impactLight.impactOccurred()
        activeEcho = nil
    }

    func applyChoice(_ choice: WeekChoice) {
        guard !state.isGameOver else { return }

        var appliedDelta: [String: Int] = [:]
        for key in StatKey.allCases {
            let rawDelta = choice.effects[key.rawValue] ?? 0
            let finalDelta = rawDelta > 0
                ? scalePositiveEffect(rawDelta, category: choice.category, modifier: state.nutrition.successModifier)
                : rawDelta
            if finalDelta != 0 {
                appliedDelta[key.rawValue] = finalDelta
                let clamped = min(max((state.stats[key.rawValue] ?? 0) + finalDelta, 0), 100)
                state.stats[key.rawValue] = clamped
            }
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

        let nutResult = applyNutritionWeek(
            age: state.age,
            totalWeeks: state.totalWeeks,
            weeksPerYear: state.paceMode.weeksPerYear,
            delta: choice.nutrition
        )

        let passive = passiveHealthMindDelta(age: state.age, nutrition: state.nutrition)
        if passive.health != 0 {
            let nextH = min(max((state.stats[StatKey.health.rawValue] ?? 0) + passive.health, 0), 100)
            state.stats[StatKey.health.rawValue] = nextH
            appliedDelta[StatKey.health.rawValue] = (appliedDelta[StatKey.health.rawValue] ?? 0) + passive.health
        }
        if passive.mind != 0 {
            let nextM = min(max((state.stats[StatKey.mind.rawValue] ?? 0) + passive.mind, 0), 100)
            state.stats[StatKey.mind.rawValue] = nextM
            appliedDelta[StatKey.mind.rawValue] = (appliedDelta[StatKey.mind.rawValue] ?? 0) + passive.mind
        }

        if let echoTemplate = choice.echo {
            scheduleEcho(echoTemplate, currentTotalWeeks: state.totalWeeks, sourceTitle: choice.title)
        }
        if let nutEcho = nutResult.echo {
            scheduleEcho(nutEcho, currentTotalWeeks: state.totalWeeks, sourceTitle: "Питание")
        }

        state.history.append(
            DecisionLogEntry(
                age: state.age,
                week: state.week,
                stage: state.stage,
                title: choice.title,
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

        // 1. Instant death when health <= 0
        if state.statValue(.health) <= 0 {
            finishLife(causeCode: "health_zero", causeText: "Истощение здоровья и накопленная нагрузка")
            return
        }

        // 2. Fatal risk roll
        if choice.fatalChance > 0.0 && Double.random(in: 0.0..<1.0) < choice.fatalChance {
            let reason = choice.fatalReason.isEmpty ? "Роковой исход опасного решения" : choice.fatalReason
            finishLife(causeCode: "fatal", causeText: reason)
            return
        }

        // 3. Advance weekly clock
        let prevStage = state.stage
        state.totalWeeks += 1
        state.week += 1
        if state.week > state.paceMode.weeksPerYear {
            state.week = 1
            state.age += 1
        }
        state.stage = LifeStage.forAge(state.age)

        // 4. Old-age mortality check (65+ rising chance, hard cap 95)
        if state.age >= 65 {
            if state.age >= AppConstants.hardCapAge {
                finishLife(causeCode: "old_age", causeText: "Предел возраста (\(state.age) лет)")
                return
            }
            let healthFactor = min(max((100.0 - Double(state.statValue(.health))) / 100.0, 0.15), 1.0)
            let baseAnnual = 0.015 + max(0.0, Double(state.age - 65)) * 0.0085
            let weekProb = (baseAnnual * healthFactor) / Double(state.paceMode.weeksPerYear)
            if Double.random(in: 0.0..<1.0) < weekProb {
                finishLife(causeCode: "old_age", causeText: "Естественная старость (\(state.age) лет)")
                return
            }
        }

        // 5. Pop and execute due delayed echo
        if let dueEcho = popDueEcho(at: state.totalWeeks) {
            let endedFromEcho = applyEcho(dueEcho)
            if endedFromEcho {
                return
            }
        }

        if state.stage != prevStage {
            impactMedium.impactOccurred()
            showStageBanner("\(state.stage.title) · \(state.age) лет")
        }

        generateAndStoreWeekChoices()
        saveState()
    }

    // MARK: - Week Generator (Exact 2 Unique Contrasting Choices + 20-Choice Anti-Dup + Food Every 2–3 Weeks)

    private func restoreOrGenerateChoices() {
        let restored = state.currentChoiceIDs.compactMap { choicesByID[$0] }
        if restored.count == AppConstants.choicesPerWeek && Set(restored.map { $0.id }).count == AppConstants.choicesPerWeek {
            currentChoices = restored
        } else {
            generateAndStoreWeekChoices()
        }
    }

    private func generateAndStoreWeekChoices() {
        var picked: [WeekChoice] = []
        var pickedIDs = Set<String>()
        let recentSet = Set(state.recentChoiceIDs)
        let lastSet = Set(state.lastWeekIDs)

        let stagePool = choicesByStage[state.stage] ?? []
        let eligible = stagePool.filter { isEligible($0) }
        let eligibleFood = eligible.filter { $0.isFood }

        var needFood = false
        if !eligibleFood.isEmpty {
            if state.weeksSinceFood >= 2 {
                needFood = true
            } else if state.nutrition.nutritionQuality < 40.0 && state.weeksSinceFood >= 1 {
                needFood = true
            } else if state.weeksSinceFood == 1 && Double.random(in: 0.0..<1.0) < 0.35 {
                needFood = true
            }
        }

        if needFood {
            if let food = pickFromTiers([
                eligibleFood.filter { !pickedIDs.contains($0.id) && !recentSet.contains($0.id) },
                eligibleFood.filter { !pickedIDs.contains($0.id) && !lastSet.contains($0.id) },
                eligibleFood.filter { !pickedIDs.contains($0.id) },
            ]) {
                picked.append(food)
                pickedIDs.insert(food.id)
            }
        }

        if picked.isEmpty {
            if let first = pickFromTiers([
                eligible.filter { !pickedIDs.contains($0.id) && !recentSet.contains($0.id) },
                eligible.filter { !pickedIDs.contains($0.id) && !lastSet.contains($0.id) },
                eligible.filter { !pickedIDs.contains($0.id) },
                stagePool.filter { !pickedIDs.contains($0.id) },
                allChoices.filter { !pickedIDs.contains($0.id) },
            ]) {
                picked.append(first)
                pickedIDs.insert(first.id)
            }
        }

        let wantContrast = Double.random(in: 0.0..<1.0) < AppConstants.contrastChance
        var secondTiers: [[WeekChoice]] = []
        if wantContrast, let anchor = picked.first {
            secondTiers.append(eligible.filter { !pickedIDs.contains($0.id) && !recentSet.contains($0.id) && $0.contrastGroup != anchor.contrastGroup })
            secondTiers.append(eligible.filter { !pickedIDs.contains($0.id) && !recentSet.contains($0.id) && $0.category != anchor.category })
            secondTiers.append(eligible.filter { !pickedIDs.contains($0.id) && !lastSet.contains($0.id) && $0.category != anchor.category })
        }
        secondTiers.append(eligible.filter { !pickedIDs.contains($0.id) && !recentSet.contains($0.id) })
        secondTiers.append(eligible.filter { !pickedIDs.contains($0.id) && !lastSet.contains($0.id) })
        secondTiers.append(eligible.filter { !pickedIDs.contains($0.id) })
        secondTiers.append(stagePool.filter { !pickedIDs.contains($0.id) })
        secondTiers.append(allChoices.filter { !pickedIDs.contains($0.id) })

        if let second = pickFromTiers(secondTiers) {
            picked.append(second)
            pickedIDs.insert(second.id)
        }

        if picked.count == 2 && Bool.random() {
            picked.swapAt(0, 1)
        }

        let sawFood = picked.contains { $0.isFood }
        state.weeksSinceFood = sawFood ? 0 : (state.weeksSinceFood + 1)

        let ids = picked.map { $0.id }
        currentChoices = picked
        state.currentChoiceIDs = ids
        state.lastWeekIDs = ids
        state.recentChoiceIDs.append(contentsOf: ids)
        while state.recentChoiceIDs.count > AppConstants.recentChoiceMemory {
            state.recentChoiceIDs.removeFirst()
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

    private func pickFromTiers(_ tiers: [[WeekChoice]]) -> WeekChoice? {
        for candidates in tiers where !candidates.isEmpty {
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

    private func applyEcho(_ echo: ScheduledEcho) -> Bool {
        var applied: [String: Int] = [:]
        for key in StatKey.allCases {
            let dv = echo.effects[key.rawValue] ?? 0
            if dv != 0 {
                applied[key.rawValue] = dv
                state.stats[key.rawValue] = min(max((state.stats[key.rawValue] ?? 0) + dv, 0), 100)
            }
        }
        if let nutDelta = echo.nutrition {
            _ = applyNutritionWeek(age: state.age, totalWeeks: state.totalWeeks, weeksPerYear: state.paceMode.weeksPerYear, delta: nutDelta)
        }
        var addedFlags: [String] = []
        for fl in echo.addFlags where !fl.isEmpty {
            if !state.flags.contains(fl) { addedFlags.append(fl) }
            state.flags.insert(fl)
        }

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
                consequenceNote: echo.logNote
            )
        )

        impactMedium.impactOccurred()
        let deltaStr = formatDeltaLine(delta: applied, weightDeltaKg: 0, qualityDelta: 0)
        activeEcho = EchoAlert(title: echo.title, body: echo.logNote, deltasLine: deltaStr)

        if state.statValue(.health) <= 0 {
            finishLife(causeCode: "health_zero", causeText: "Осложнение после старого решения: \(echo.title)")
            return true
        }
        if echo.fatalChance > 0.0 && Double.random(in: 0.0..<1.0) < echo.fatalChance {
            let reason = echo.fatalReason.isEmpty ? echo.title : echo.fatalReason
            finishLife(causeCode: "fatal", causeText: reason)
            return true
        }
        return false
    }

    // MARK: - Nutrition System

    private func applyNutritionWeek(
        age: Int,
        totalWeeks: Int,
        weeksPerYear: Int,
        delta: NutritionDelta?
    ) -> (qualityDelta: Double, weightDeltaKg: Double, echo: EchoTemplate?) {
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
                nut.malnutritionPenaltyCm = min(nut.malnutritionPenaltyCm + abs(hBonus) * 1.4, AppConstants.maxMalnutritionPenaltyCm)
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
        let _ = prevHeight
        return (nut.nutritionQuality - prevQuality, nut.weightKg - prevWeight, echoOut)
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
        var mod = 1.0 + nut.successBonusAccum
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
        nut.successModifier = min(max(mod, 0.70), 1.45)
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

    // MARK: - Endings (Exact 16 Parity with Android v1.3.0)

    private func finishLife(causeCode: String, causeText: String) {
        state.deathCause = causeCode
        state.deathCauseText = causeText
        let endingID = resolveEndingID(causeCode: causeCode)
        state.currentEndingID = endingID
        state.isGameOver = true
        unlockedEndings.insert(endingID)
        saveMeta()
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

    var currentEnding: EndingItem? {
        endingsByID[state.currentEndingID] ?? endingsByID["ordinary_life"]
    }

    var keyHistoryEntries: [DecisionLogEntry] {
        let important = state.history.filter { $0.isEcho || $0.isHeavy || !$0.setFlags.isEmpty }
        let others = state.history.filter { !$0.isEcho && !$0.isHeavy && $0.setFlags.isEmpty }
        var picked = Array(important.suffix(8))
        let rem = 8 - picked.count
        if rem > 0 {
            picked.append(contentsOf: others.suffix(rem))
        }
        return picked
    }

    // MARK: - Tooltips & Banners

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
            subtitle: "Этап: \(state.stage.title)",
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

    private func formatDeltaLine(delta: [String: Int], weightDeltaKg: Double, qualityDelta: Double) -> String {
        var parts: [String] = []
        for sk in StatKey.allCases {
            let dv = delta[sk.rawValue] ?? 0
            if dv != 0 {
                parts.append(dv > 0 ? "+\(dv) \(sk.label)" : "\(dv) \(sk.label)")
            }
        }
        if abs(qualityDelta) >= 0.5 {
            parts.append(String(format: "%@%.0f%% пит.", qualityDelta > 0 ? "+" : "", qualityDelta))
        }
        if abs(weightDeltaKg) >= 0.15 {
            parts.append(String(format: "%@%.1f кг", weightDeltaKg > 0 ? "+" : "", weightDeltaKg))
        }
        return parts.joined(separator: "  ")
    }

    private func showDeltaToast(delta: [String: Int], weightDeltaKg: Double, qualityDelta: Double) {
        let line = formatDeltaLine(delta: delta, weightDeltaKg: weightDeltaKg, qualityDelta: qualityDelta)
        guard !line.isEmpty else { return }
        echoTask?.cancel()
        lastDeltaText = line
        echoTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_900_000_000)
            guard !Task.isCancelled else { return }
            self?.lastDeltaText = nil
        }
    }

    private func showStageBanner(_ text: String) {
        stageTask?.cancel()
        stageBannerText = text
        stageTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard !Task.isCancelled else { return }
            self?.stageBannerText = nil
        }
    }

    // MARK: - Persistence

    private func saveState() {
        if let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: Self.saveKey)
        }
    }

    private func loadSavedState() -> GameState? {
        guard let data = UserDefaults.standard.data(forKey: Self.saveKey) else { return nil }
        return try? JSONDecoder().decode(GameState.self, from: data)
    }

    private func saveMeta() {
        let arr = Array(unlockedEndings)
        UserDefaults.standard.set(arr, forKey: Self.metaKey)
    }

    private func loadMeta() {
        if let arr = UserDefaults.standard.array(forKey: Self.metaKey) as? [String] {
            unlockedEndings = Set(arr)
        }
    }

    // MARK: - Silent iOS Release Update Checker

    func checkForUpdates() {
        guard let url = URL(string: AppConstants.repoLatestReleaseURL) else { return }
        var req = URLRequest(url: url)
        req.timeoutInterval = 8.0
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("TheCost-iOS/\(AppConstants.version)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.dataTask(with: req) { [weak self] data, response, _ in
            guard let self = self,
                  let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let data = data,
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
                    let info = UpdateInfo(id: tag, version: remoteVer, changelog: body, downloadURL: dl)
                    Task { @MainActor in
                        self.availableUpdate = info
                    }
                }
                break
            }
        }.resume()
    }

    static func isNewerVersion(remote: String, local: String) -> Bool {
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
