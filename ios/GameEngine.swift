// The Cost — Game Engine, State Machine & Persistence (v1.2.0)

import Foundation
import SwiftUI
import UIKit

@MainActor
final class GameEngine: ObservableObject {
    private static let storageKey = "the_cost_saved_state_v1_2_0"
    private static let monthsPerSecondBase: Double = 10.0

    @Published var state: GameState
    @Published var isPlaying = false
    @Published var speedMultiplier: Double = 1.0
    @Published var isAutoLife = false
    @Published var activePrompt: ChoicePrompt? = nil
    @Published var showFinale = false
    @Published var visualBgRGB: RGBColor
    @Published var wombPulseTime: Double = 0.0
    @Published var companionAlpha: Double = 0.0
    @Published var childrenAlpha: Double = 0.0
    @Published var prisonAlpha: Double = 0.0
    @Published var elderTiltDeg: Double = 0.0
    @Published var walkPhase: Double = 0.0

    private var lastTickDate = Date(), lastSaveDate = Date.distantPast
    private let haptic = UIImpactFeedbackGenerator(style: .medium)
    private var tempChildNames: [String] = []

    init() {
        let loaded = Self.loadSavedState(), initial = loaded ?? GameState()
        state = initial; visualBgRGB = initial.targetBgRGB
        prisonAlpha = initial.inPrison ? 1.0 : 0.0; elderTiltDeg = initial.month >= 697 ? 6.0 : 0.0
        companionAlpha = Self.targetCompanionAlpha(for: initial); childrenAlpha = Self.targetChildrenAlpha(for: initial)
        if loaded == nil || (Int(initial.month.rounded(.down)) <= -9 && !initial.completedMilestones.contains(-9)) {
            activePrompt = .start
        } else if initial.month >= AppConstants.maxMonth { showFinale = true }
        haptic.prepare()
    }

    // Driven at 60 fps by ContentView via Timer.publish.
    func tick(at now: Date) {
        let dt = min(max(now.timeIntervalSince(lastTickDate), 0.0), 0.05)
        lastTickDate = now; wombPulseTime += dt
        if isPlaying && activePrompt == nil && !showFinale {
            let prev = state.month, next = min(AppConstants.maxMonth, prev + dt * Self.monthsPerSecondBase * speedMultiplier)
            advanceMonth(from: prev, to: next); walkPhase += dt * 4.5 * speedMultiplier
            if now.timeIntervalSince(lastSaveDate) > 1.5 { saveState(); lastSaveDate = now }
        }
        let k = min(1.0, dt * 6.0)
        visualBgRGB = RGBColor.lerp(visualBgRGB, state.targetBgRGB, t: k)
        prisonAlpha += ((state.inPrison ? 1.0 : 0.0) - prisonAlpha) * k
        elderTiltDeg += ((state.month >= 697 ? 6.0 : 0.0) - elderTiltDeg) * k
        companionAlpha += (Self.targetCompanionAlpha(for: state) - companionAlpha) * k
        childrenAlpha += (Self.targetChildrenAlpha(for: state) - childrenAlpha) * k
    }

    private static func targetCompanionAlpha(for s: GameState) -> Double {
        (s.inPrison || s.month <= 0) ? 0.0 : ((s.month <= 144 || (s.married && s.month >= 324)) ? 1.0 : 0.0)
    }

    private static func targetChildrenAlpha(for s: GameState) -> Double {
        (s.inPrison || s.month < 360 || s.childrenCount <= 0) ? 0.0 : 1.0
    }

    // MARK: - State Machine

    private func advanceMonth(from previous: Double, to next: Double) {
        for m in [120, 216, 264, 324, 360, 384, 420, 444, 540, 600] {
            let md = Double(m)
            if previous < md && next >= md {
                state.month = md; syncDerivedFlags(announce: true)
                if shouldTriggerPrompt(at: m) {
                    if isAutoLife { performAutoChoice(at: m) } else { triggerPrompt(for: m); saveState(); return }
                }
            }
        }
        state.month = next; syncDerivedFlags(announce: true)
        if state.month >= AppConstants.maxMonth {
            state.month = AppConstants.maxMonth; isPlaying = false; showFinale = true
            haptic.impactOccurred(); saveState()
        }
    }

    private func shouldTriggerPrompt(at m: Int) -> Bool {
        if state.completedMilestones.contains(m) { return false }
        return m == 384 ? (!state.inPrison && state.job != nil) : [-9, 120, 216, 264, 324, 360, 420].contains(m)
    }

    private func triggerPrompt(for m: Int) {
        switch m {
        case -9: activePrompt = .start; case 120: activePrompt = .hobby; case 216: activePrompt = .university
        case 264: activePrompt = .job; case 324: activePrompt = .marriage; case 360: activePrompt = .childrenCount
        case 384: activePrompt = .jobBranch; case 420: activePrompt = .moral; default: return
        }
        isPlaying = false; haptic.impactOccurred()
    }

    private func markDone(_ m: Int) {
        if !state.completedMilestones.contains(m) {
            state.completedMilestones.append(m)
            state.completedMilestones.sort()
        }
    }

    private func log(_ month: Int, _ stage: String, _ value: String) {
        state.history.append(DecisionRecord(month: month, stageTitle: stage, value: value))
    }

    private func finishChoice() {
        activePrompt = nil
        isPlaying = true
        saveState()
    }

    private func syncDerivedFlags(announce: Bool) {
        let m = state.month
        if m >= Double(AppConstants.autoAgingMonth) && !state.hasAutoAging50 {
            state.hasAutoAging50 = true
            state.wearsGlasses = true
            if announce { log(AppConstants.autoAgingMonth, "50 лет", "Седина (45%) и очки") }
        } else if m < Double(AppConstants.autoAgingMonth) {
            state.hasAutoAging50 = false
        }

        switch state.crimePath {
        case .honest:
            state.inPrison = false; state.exPrisoner = false
            state.inTheftRecovery = false; state.hasRecoveredFromTheft = false
        case .theft:
            state.inPrison = false; state.exPrisoner = false
            let inWin = m >= Double(AppConstants.theftStart) && m < Double(AppConstants.theftEnd)
            let pastWin = m >= Double(AppConstants.theftEnd)
            if announce && state.inTheftRecovery && pastWin { log(AppConstants.theftEnd, "Восстановление", "Два года без работы позади") }
            state.inTheftRecovery = inWin
            state.hasRecoveredFromTheft = pastWin
        case .major:
            state.inTheftRecovery = false; state.hasRecoveredFromTheft = false
            let inWin = m >= Double(AppConstants.prisonStart) && m < Double(AppConstants.prisonEnd)
            let pastWin = m >= Double(AppConstants.prisonEnd)
            if announce && state.inPrison && pastWin { log(AppConstants.prisonEnd, "Освобождение", "На свободе (после срока)") }
            state.inPrison = inWin
            state.exPrisoner = pastWin
        }
    }

    // MARK: - Playback Controls

    func togglePlayback() {
        if showFinale { showFinale = false; seek(to: AppConstants.minMonth); isPlaying = true; return }
        guard activePrompt == nil else { return }
        isPlaying.toggle()
        saveState()
    }

    func toggleSpeed() { speedMultiplier = speedMultiplier >= 2.0 ? 1.0 : 2.0 }

    func seek(to target: Double) {
        state.month = min(max(target, AppConstants.minMonth), AppConstants.maxMonth)
        activePrompt = nil
        showFinale = state.month >= AppConstants.maxMonth
        syncDerivedFlags(announce: false)
        saveState()
    }

    // MARK: - Decision Handlers

    func submitStart(gender: Gender, customName: String, country: Country, parents: ParentsType, skinIndex: Int, hairIndex: Int, hairStyle: Int, hasBeard: Bool) {
        let trimmed = customName.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmed.isEmpty ? gender.presetNames[0] : trimmed
        state.gender = gender; state.playerName = name; state.country = country; state.parents = parents
        state.skinIndex = max(0, min(4, skinIndex)); state.hairIndex = max(0, min(4, hairIndex))
        state.hairStyle = max(0, min(3, hairStyle)); state.hasBeard = (gender == .male) && hasBeard
        state.pathCode = GameState.generatePathCode(seed: Int.random(in: 1000...9999))
        markDone(-9); log(-9, "Старт", "\(name) (\(gender.title)), \(country.title), \(parents.title)")
        finishChoice()
    }

    func chooseHobby(_ h: Hobby) { state.hobby = h; markDone(120); log(120, "Хобби", h.title); finishChoice() }

    func chooseUniversity(_ u: University) {
        state.university = u
        if let job = state.job, !u.availableJobs.contains(job) { state.job = nil; state.jobBranch = nil }
        markDone(216); log(216, "Образование", u.title); finishChoice()
    }

    func chooseJob(_ j: Job) { state.job = j; state.jobBranch = nil; markDone(264); log(264, "Профессия", j.title); finishChoice() }

    func chooseMarriage(marry: Bool) {
        if marry { activePrompt = .marriageCandidate; haptic.impactOccurred(); return }
        state.married = false; state.spouseId = nil; state.spouseName = nil; state.spouseTrait = nil
        markDone(324); log(324, "Личная жизнь", "Остаться свободным"); finishChoice()
    }

    func chooseSpouse(_ opt: SpouseOption) {
        state.married = true; state.spouseId = opt.id; state.spouseName = opt.name
        state.spouseTrait = opt.trait; state.spouseColorHex = opt.colorHex
        markDone(324); log(324, "Брак", "\(opt.name) (\(opt.trait))"); finishChoice()
    }

    func chooseChildrenCount(_ count: Int) {
        let safe = max(0, min(2, count))
        tempChildNames = []
        if safe == 0 {
            state.childrenCount = 0; state.childrenNames = []
            markDone(360); log(360, "Дети", "Без детей"); finishChoice(); return
        }
        activePrompt = .childNaming(index: 0, total: safe)
        haptic.impactOccurred()
    }

    func submitChildName(_ raw: String, index: Int, total: Int) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmed.isEmpty ? ChildNamePresets.options(forChildIndex: index)[0] : trimmed
        if index < tempChildNames.count { tempChildNames[index] = name } else { tempChildNames.append(name) }
        if index + 1 < total { activePrompt = .childNaming(index: index + 1, total: total); haptic.impactOccurred(); return }
        state.childrenCount = total; state.childrenNames = tempChildNames
        markDone(360); log(360, "Дети", "\(total): \(tempChildNames.joined(separator: ", "))"); finishChoice()
    }

    func chooseJobBranch(_ b: JobBranch) {
        state.jobBranch = b; markDone(384)
        log(384, "Ветка карьеры", state.job?.branchTitle(b) ?? b.rawValue); finishChoice()
    }

    func chooseMoral(_ path: CrimePath) {
        state.crimePath = path; markDone(420); syncDerivedFlags(announce: false)
        log(420, "Моральная развилка", path.title); finishChoice()
    }

    // MARK: - Auto-Life, Reset & Manual Config

    func startNewAutoLife() {
        var next = GameState()
        let g: Gender = Bool.random() ? .male : .female
        next.gender = g; next.playerName = g.presetNames.randomElement() ?? g.presetNames[0]
        next.skinIndex = Int.random(in: 0...4); next.hairIndex = Int.random(in: 0...4)
        next.hairStyle = Int.random(in: 0...3); next.hasBeard = (g == .male) && Bool.random()
        next.country = Country.allCases.randomElement() ?? .easterneurope
        next.parents = ParentsType.allCases.randomElement() ?? .full
        next.pathCode = GameState.generatePathCode(seed: Int.random(in: 1000...9999))
        next.completedMilestones = [-9]
        next.history = [DecisionRecord(month: -9, stageTitle: "Старт", value: "\(next.playerName) (\(g.title)), \(next.country.title), \(next.parents.title)")]
        state = next; visualBgRGB = next.targetBgRGB
        isAutoLife = true; speedMultiplier = 2.0; activePrompt = nil; showFinale = false; isPlaying = true
        haptic.impactOccurred(); saveState()
    }

    func startFreshManualLife() {
        state = GameState(); visualBgRGB = state.targetBgRGB
        isAutoLife = false; speedMultiplier = 1.0; showFinale = false; isPlaying = false; activePrompt = .start
        haptic.impactOccurred(); saveState()
    }

    private func performAutoChoice(at m: Int) {
        switch m {
        case 120: let h = Hobby.allCases.randomElement() ?? .reading; state.hobby = h; markDone(120); log(120, "Хобби", h.title)
        case 216: let u = University.allCases.randomElement() ?? .tech; state.university = u; markDone(216); log(216, "Образование", u.title)
        case 264: let j = state.university.availableJobs.randomElement() ?? .programmer; state.job = j; markDone(264); log(264, "Профессия", j.title)
        case 324:
            if Bool.random(), let opt = SpouseOption.candidates(for: state.gender).randomElement() {
                state.married = true; state.spouseId = opt.id; state.spouseName = opt.name; state.spouseTrait = opt.trait; state.spouseColorHex = opt.colorHex
                log(324, "Брак", "\(opt.name) (\(opt.trait))")
            } else {
                state.married = false; state.spouseId = nil; state.spouseName = nil; state.spouseTrait = nil
                log(324, "Личная жизнь", "Остаться свободным")
            }
            markDone(324)
        case 360:
            let count = Int.random(in: 0...2); state.childrenCount = count
            state.childrenNames = (0..<count).map { ChildNamePresets.options(forChildIndex: $0).randomElement() ?? ChildNamePresets.options(forChildIndex: $0)[0] }
            markDone(360); log(360, "Дети", count == 0 ? "Без детей" : "\(count): \(state.childrenNames.joined(separator: ", "))")
        case 384:
            if !state.inPrison, let job = state.job { let b: JobBranch = Bool.random() ? .branchA : .branchB; state.jobBranch = b; markDone(384); log(384, "Ветка карьеры", job.branchTitle(b)) }
        case 420: let c = CrimePath.allCases.randomElement() ?? .honest; state.crimePath = c; markDone(420); syncDerivedFlags(announce: false); log(420, "Моральная развилка", c.title)
        default: break
        }
    }

    func applyManualConfig(_ updated: GameState) {
        var next = updated
        let p = next.playerName.trimmingCharacters(in: .whitespacesAndNewlines)
        next.playerName = p.isEmpty ? next.gender.presetNames[0] : p
        next.skinIndex = max(0, min(4, next.skinIndex)); next.hairIndex = max(0, min(4, next.hairIndex))
        next.hairStyle = max(0, min(3, next.hairStyle))
        if next.gender == .female { next.hasBeard = false }
        if let j = next.job, !next.university.availableJobs.contains(j) { next.job = next.university.availableJobs.first }
        if next.married {
            let list = SpouseOption.candidates(for: next.gender)
            let s = list.first { $0.id == next.spouseId } ?? list[0]
            next.spouseId = s.id; next.spouseName = s.name; next.spouseTrait = s.trait; next.spouseColorHex = s.colorHex
        } else {
            next.spouseId = nil; next.spouseName = nil; next.spouseTrait = nil
        }
        let k = max(0, min(2, next.childrenCount))
        next.childrenCount = k
        next.childrenNames = (0..<k).map { idx in
            let raw = idx < next.childrenNames.count ? next.childrenNames[idx].trimmingCharacters(in: .whitespacesAndNewlines) : ""
            return raw.isEmpty ? ChildNamePresets.options(forChildIndex: idx)[0] : raw
        }
        next.completedMilestones = [-9, 120, 216, 264, 324, 360, 384, 420]
        next.history = [DecisionRecord(month: Int(next.month), stageTitle: "Вручную", value: "\(next.playerName), \(next.country.title), \(next.crimePath.title)")]
        state = next; syncDerivedFlags(announce: false); visualBgRGB = state.targetBgRGB
        activePrompt = nil; showFinale = state.month >= AppConstants.maxMonth; isAutoLife = false
        saveState()
    }

    // MARK: - Persistence (UserDefaults + Codable)

    func saveState() {
        if let data = try? JSONEncoder().encode(state) { UserDefaults.standard.set(data, forKey: Self.storageKey) }
    }

    private static func loadSavedState() -> GameState? {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(GameState.self, from: data),
              decoded.version == AppConstants.version else { return nil }
        return decoded
    }
}
