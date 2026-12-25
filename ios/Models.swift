// The Cost — Data Models, Palettes, Metadata & State Schema (v1.5.0)

import Foundation
import SwiftUI

enum AppConstants {
    static let appName = "The Cost"
    static let version = "1.5.0"
    static let repoLatestReleaseURL = "https://api.github.com/repos/CilaNim/cena-vybora/releases"
    static let bufferPoolSize = 10
    static let choicesPerWeek = 2
    static let normalWeeksPerYear = 52
    static let recentChoiceMemory = 20
    static let contrastChance = 0.72
    static let hardCapAge = 95
    static let nutritionWindow = 8
    static let startHeightCm = 50.0
    static let startWeightKg = 3.4
    static let defaultGeneticCm = 176.0
    static let maxMalnutritionPenaltyCm = 12.0
    static let maxElderShrinkCm = 3.0
    static let heavyStatsThreshold = 18
    static let maxRelicSlots = 4
    static let maxInheritedRelics = 2
    static let dreamMilestoneAges: [Int] = [3, 7, 18, 26, 60]
    static let shadowTriggerMin = 20.0
    static let shadowTriggerChance = 0.35
    static let dreamCooldownYears = 4
    static let crisisAnnualChance = 0.01
    static let crisisCooldownYears = 5
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

enum AppPalette {
    static let night = Color(hex: 0x181425)
    static let slate = Color(hex: 0x262B44)
    static let steelDark = Color(hex: 0x3A4466)
    static let coldGrey = Color(hex: 0x5A6988)
    static let steelLight = Color(hex: 0x8B9BB4)
    static let softWhite = Color(hex: 0xE4E8F0)
    static let darkBrown = Color(hex: 0x3E2731)
    static let brick = Color(hex: 0x733E39)
    static let ochre = Color(hex: 0xB86F50)
    static let skinLight = Color(hex: 0xE4A672)
    static let amber = Color(hex: 0xFEAE34)
    static let softYellow = Color(hex: 0xFEE761)
    static let green = Color(hex: 0x63C74D)
    static let darkGreen = Color(hex: 0x3E8948)
    static let red = Color(hex: 0xE43B44)
    static let cyan = Color(hex: 0x2CE8F5)
    static let foodTint = Color(hex: 0x243331)
    static let crimson = Color(hex: 0x8B2635)
    static let crisisBg = Color(hex: 0x24151C)
    static let dreamBg = Color(hex: 0x16161A)
    static let dreamBorder = Color(hex: 0xEAEAEA)
}

enum LifeStage: String, Codable, CaseIterable, Identifiable {
    case infant
    case child
    case teen
    case young
    case adult
    case elder

    var id: String { rawValue }

    var title: String {
        switch self {
        case .infant: return "Младенчество"
        case .child: return "Детство"
        case .teen: return "Школа и юность"
        case .young: return "Старт пути"
        case .adult: return "Взрослая жизнь"
        case .elder: return "Старость"
        }
    }

    var jsonResourceName: String {
        switch self {
        case .infant: return "stage_0_infant"
        case .child: return "stage_1_child"
        case .teen: return "stage_2_teen"
        case .young: return "stage_3_young"
        case .adult: return "stage_4_adult"
        case .elder: return "stage_5_elder"
        }
    }

    static func forAge(_ age: Int) -> LifeStage {
        if age <= 2 { return .infant }
        if age <= 6 { return .child }
        if age <= 17 { return .teen }
        if age <= 25 { return .young }
        if age <= 59 { return .adult }
        return .elder
    }
}

enum AvatarStage: String, Codable, CaseIterable {
    case infant
    case child
    case teen
    case adult
    case elder

    static func forAge(_ age: Int) -> AvatarStage {
        if age <= 2 { return .infant }
        if age <= 11 { return .child }
        if age <= 17 { return .teen }
        if age <= 59 { return .adult }
        return .elder
    }
}

enum AvatarBuild: String, Codable, CaseIterable {
    case thin
    case normal
    case heavy

    static func forBMI(_ bmi: Double, age: Int) -> AvatarBuild {
        if age < 6 { return .normal }
        if bmi < 18.5 { return .thin }
        if bmi > 28.0 { return .heavy }
        return .normal
    }
}

enum LifeGraphMode: String, CaseIterable, Identifiable {
    case stats
    case body

    var id: String { rawValue }

    var title: String {
        switch self {
        case .stats: return "Статы"
        case .body: return "Тело"
        }
    }
}

enum StatKey: String, Codable, CaseIterable, Identifiable {
    case health
    case mind
    case morality
    case money
    case bonds

    var id: String { rawValue }

    var label: String {
        switch self {
        case .health: return "Здоровье"
        case .mind: return "Рассудок"
        case .morality: return "Мораль"
        case .money: return "Деньги"
        case .bonds: return "Связи"
        }
    }

    var symbolName: String {
        switch self {
        case .health: return "heart.fill"
        case .mind: return "brain.head.profile"
        case .morality: return "scale.3d"
        case .money: return "dollarsign.circle.fill"
        case .bonds: return "person.2.fill"
        }
    }

    var color: Color {
        switch self {
        case .health: return AppPalette.green
        case .mind: return AppPalette.cyan
        case .morality: return AppPalette.softWhite
        case .money: return AppPalette.amber
        case .bonds: return AppPalette.skinLight
        }
    }

    var startValue: Int {
        switch self {
        case .health: return 78
        case .mind: return 70
        case .morality: return 62
        case .money: return 28
        case .bonds: return 72
        }
    }

    func stageDescription(for stage: LifeStage) -> String {
        switch (self, stage) {
        case (.health, .infant): return "Иммунитет, сон и переносимость инфекций в первые годы. При 0 жизнь обрывается."
        case (.health, .child): return "Запас сил для роста, игр и первых сезонов в детском саду."
        case (.health, .teen): return "Выносливость в школе, спорте и устойчивость к переутомлению."
        case (.health, .young): return "Восстановление после переработок, режима и питания."
        case (.health, .adult): return "Ресурс сердца, сна и спины под нагрузками работы и быта."
        case (.health, .elder): return "Способность двигаться без боли и выдерживать хронические болезни."

        case (.mind, .infant): return "Чувство безопасности, спокойный сон и отсутствие постоянного стресса."
        case (.mind, .child): return "Настроение, любознательность и устойчивость к детским страхам."
        case (.mind, .teen): return "Концентрация, самооценка и защита от давления сверстников."
        case (.mind, .young): return "Ясность головы на экзаменах, старте работы и в первых кризисах."
        case (.mind, .adult): return "Стрессоустойчивость, интерес к делу и защита от выгорания."
        case (.mind, .elder): return "Память, интерес к жизни и внутреннее спокойствие."

        case (.morality, .infant): return "Базовое привыкание к границам и реакции на правила дома."
        case (.morality, .child): return "Честность перед родителями и умение не обижать других."
        case (.morality, .teen): return "Репутация в классе, выбор между подлостью и прямотой."
        case (.morality, .young): return "Чистота договоров, отношение к чужой работе и закону."
        case (.morality, .adult): return "Вес твоего слова в делах, семье и перед самим собой."
        case (.morality, .elder): return "Ощущение, что прожитое не требует оправданий."

        case (.money, .infant): return "Достаток семьи: смесь, врачи, одежда и спокойствие дома."
        case (.money, .child): return "Возможности семьи на кружки, питание и быт."
        case (.money, .teen): return "Карманные деньги, первые подработки и подготовка к старту."
        case (.money, .young): return "Оплата жилья, учёбы и защита от долгов и дешёвых перекусов."
        case (.money, .adult): return "Доход, ипотека, подушка безопасности и платная медицина."
        case (.money, .elder): return "Пенсия, накопления на лекарства и независимость."

        case (.bonds, .infant): return "Привязанность к родителям и отклик на плач и страх."
        case (.bonds, .child): return "Друзья во дворе, доверие дома и первые примирения."
        case (.bonds, .teen): return "Поддержка друзей, первые отношения и доверие с родителями."
        case (.bonds, .young): return "Партнёр, круг общения и те, кто выручит в трудную неделю."
        case (.bonds, .adult): return "Семья, дети, проверенные друзья и опора в кризисе."
        case (.bonds, .elder): return "Живые звонки, внуки и люди рядом в старости."
        }
    }
}

enum HistoryFilter: String, CaseIterable, Identifiable {
    case all
    case food
    case heavy
    case stage

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "Все"
        case .food: return "Еда"
        case .heavy: return "Эхо / Цена"
        case .stage: return "По этапу"
        }
    }
}

enum FlagDescriptions {
    static let map: [String: String] = [
        "backed_friend": "Прикрыл друга в сложный момент",
        "betrayed_friend": "Подставил или предал друга",
        "burned_out": "Накопил тяжёлое выгорание",
        "clear_goal": "Выбрал понятную цель на годы вперёд",
        "divorced": "Прошёл через развод",
        "drinking_habit": "Закрепилась привычка к алкоголю",
        "fixed_old_wrong": "Признал и исправил старую ошибку",
        "has_career_start": "Закрепил устойчивый старт в карьере",
        "has_child": "Есть ребёнок",
        "has_debt": "Есть непогашенные долги",
        "has_mortgage": "Взял ипотеку на жильё",
        "has_partner": "В постоянных отношениях",
        "has_pet": "Дома живёт питомец",
        "has_two_children": "Воспитывает двоих детей",
        "helped_parents": "Регулярно помогал родителям",
        "honest_bankruptcy": "Честно закрыл дело без серых схем",
        "left_home_early": "Рано уехал жить самостоятельно",
        "lied_in_childhood": "Скрыл проступок ложью в детстве",
        "lied_to_boss": "Скрыл ошибку перед руководством",
        "lived_for_others": "Часто выбирал чужие ожидания",
        "married": "Состоит или состоял в браке",
        "owns_business": "Запустил собственное дело",
        "pension_fund": "Сформировал запас на старость",
        "refused_to_apologize": "Отказался признавать прошлую вину",
        "saved_stranger": "Помог незнакомцу без выгоды",
        "shady_past": "Есть эпизоды с законом или серыми схемами",
        "skipped_vaccine": "Пропустил плановую прививку",
        "stayed_for_family": "Остался рядом ради семьи",
        "took_shady_loan": "Взял деньги на серых условиях",
        "tried_smoking": "Курит или курил регулярно",
        "untreated_tooth": "Отложил лечение зуба",
        "vaccinated": "Прошёл плановую вакцинацию",
        "was_bully": "Обижал слабых в школе",
        "will_written": "Оформил завещание заранее",
    ]
}

struct YearlyHistoryPoint: Codable, Identifiable, Equatable {
    var id: Int { age }
    let age: Int
    let health: Int
    let mind: Int
    let money: Int
    let heightCm: Double
    let weightKg: Double
}

struct AchievementDef: Identifiable, Equatable {
    let id: String
    let title: String
    let desc: String

    static let all: [AchievementDef] = [
        AchievementDef(id: "iron_regimen", title: "Железный режим", desc: "Держать качество питания > 80% пять лет подряд."),
        AchievementDef(id: "giant_height", title: "Рост великана", desc: "Вырасти до 184 см и выше."),
        AchievementDef(id: "tycoon", title: "Магнат", desc: "Накопить Деньги ≥ 95 в любой момент жизни."),
        AchievementDef(id: "clean_conscience", title: "Чистая совесть", desc: "Завершить жизнь с Моралью ≥ 85 без серых схем."),
        AchievementDef(id: "dark_path", title: "Тёмный путь", desc: "Завершить жизнь с Моралью ≤ 25 или серым прошлым."),
        AchievementDef(id: "dynasty", title: "Династия", desc: "Дойти до 3-го поколения в семейной линии."),
        AchievementDef(id: "marathon", title: "Марафонец", desc: "Дожить до 90 лет и старше."),
        AchievementDef(id: "speedrun_fate", title: "Спидран судьбы", desc: "Завершить жизнь в Быстром режиме (по годам)."),
        AchievementDef(id: "echo_survivor", title: "Переживший эхо", desc: "Пережить 3 отложенных «Эхо» за одну жизнь."),
        AchievementDef(id: "family_circle", title: "Большая семья", desc: "Брак, дети и Связи ≥ 75 одновременно."),
        AchievementDef(id: "peak_success", title: "На пике формы", desc: "Разогнать множитель успеха до x1.25 и выше."),
        AchievementDef(id: "all_stages", title: "Полный круг", desc: "Дойти до старости (60+ лет)."),
        AchievementDef(id: "collector_half", title: "Полпути к истине", desc: "Открыть 8 из 16 концовок."),
        AchievementDef(id: "collector_all", title: "Все грани цены", desc: "Открыть все 16 из 16 концовок."),
    ]
}

struct EndingUnlockMeta: Codable, Equatable {
    let date: String
    let generation: Int
    let age: Int
}

struct AchievementUnlockMeta: Codable, Equatable {
    let date: String
    let generation: Int
}

struct MetaProgressData: Codable, Equatable {
    var unlockedEndings: [String: EndingUnlockMeta] = [:]
    var unlockedAchievements: [String: AchievementUnlockMeta] = [:]
    var maxGeneration: Int = 1
    var totalRuns: Int = 0
    var isFastMode: Bool = false
    var enableFilmGrain: Bool = true
    var lineageRelics: [EquippedRelic] = []
    var lineageParentGeneration: Int = 1
    var lineageParentDeathAge: Int = 0

    enum CodingKeys: String, CodingKey {
        case unlockedEndings
        case unlockedAchievements
        case maxGeneration
        case totalRuns
        case isFastMode
        case enableFilmGrain
        case lineageRelics
        case lineageParentGeneration
        case lineageParentDeathAge
    }

    init(
        unlockedEndings: [String: EndingUnlockMeta] = [:],
        unlockedAchievements: [String: AchievementUnlockMeta] = [:],
        maxGeneration: Int = 1,
        totalRuns: Int = 0,
        isFastMode: Bool = false,
        enableFilmGrain: Bool = true,
        lineageRelics: [EquippedRelic] = [],
        lineageParentGeneration: Int = 1,
        lineageParentDeathAge: Int = 0
    ) {
        self.unlockedEndings = unlockedEndings
        self.unlockedAchievements = unlockedAchievements
        self.maxGeneration = maxGeneration
        self.totalRuns = totalRuns
        self.isFastMode = isFastMode
        self.enableFilmGrain = enableFilmGrain
        self.lineageRelics = lineageRelics
        self.lineageParentGeneration = lineageParentGeneration
        self.lineageParentDeathAge = lineageParentDeathAge
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        unlockedEndings = try c.decodeIfPresent([String: EndingUnlockMeta].self, forKey: .unlockedEndings) ?? [:]
        unlockedAchievements = try c.decodeIfPresent([String: AchievementUnlockMeta].self, forKey: .unlockedAchievements) ?? [:]
        maxGeneration = max(1, try c.decodeIfPresent(Int.self, forKey: .maxGeneration) ?? 1)
        totalRuns = max(0, try c.decodeIfPresent(Int.self, forKey: .totalRuns) ?? 0)
        isFastMode = try c.decodeIfPresent(Bool.self, forKey: .isFastMode) ?? false
        enableFilmGrain = try c.decodeIfPresent(Bool.self, forKey: .enableFilmGrain) ?? true
        lineageRelics = try c.decodeIfPresent([EquippedRelic].self, forKey: .lineageRelics) ?? []
        lineageParentGeneration = max(1, try c.decodeIfPresent(Int.self, forKey: .lineageParentGeneration) ?? 1)
        lineageParentDeathAge = max(0, try c.decodeIfPresent(Int.self, forKey: .lineageParentDeathAge) ?? 0)
    }
}

struct StatRangeRule: Codable, Equatable {
    let min: Int?
    let max: Int?
}

struct NutritionDelta: Codable, Equatable {
    let qualityDelta: Double
    let weightDeltaKg: Double
    let heightBonusCm: Double
    let successBonus: Double

    enum CodingKeys: String, CodingKey {
        case qualityDelta = "quality_delta"
        case weightDeltaKg = "weight_delta_kg"
        case heightBonusCm = "height_bonus_cm"
        case successBonus = "success_bonus"
    }

    init(qualityDelta: Double = 0, weightDeltaKg: Double = 0, heightBonusCm: Double = 0, successBonus: Double = 0) {
        self.qualityDelta = qualityDelta
        self.weightDeltaKg = weightDeltaKg
        self.heightBonusCm = heightBonusCm
        self.successBonus = successBonus
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        qualityDelta = try c.decodeIfPresent(Double.self, forKey: .qualityDelta) ?? 0
        weightDeltaKg = try c.decodeIfPresent(Double.self, forKey: .weightDeltaKg) ?? 0
        heightBonusCm = try c.decodeIfPresent(Double.self, forKey: .heightBonusCm) ?? 0
        successBonus = try c.decodeIfPresent(Double.self, forKey: .successBonus) ?? 0
    }
}

struct EchoTemplate: Codable, Equatable {
    let delayMinWeeks: Int
    let delayMaxWeeks: Int
    let title: String
    let logNote: String
    let effects: [String: Int]
    let nutrition: NutritionDelta?
    let addFlags: [String]
    let fatalChance: Double
    let fatalReason: String

    enum CodingKeys: String, CodingKey {
        case delayMinWeeks = "delay_min_weeks"
        case delayMaxWeeks = "delay_max_weeks"
        case title
        case logNote = "log_note"
        case effects
        case nutrition
        case addFlags = "add_flags"
        case fatalChance = "fatal_chance"
        case fatalReason = "fatal_reason"
    }

    init(
        delayMinWeeks: Int,
        delayMaxWeeks: Int,
        title: String,
        logNote: String,
        effects: [String: Int],
        nutrition: NutritionDelta? = nil,
        addFlags: [String] = [],
        fatalChance: Double = 0,
        fatalReason: String = ""
    ) {
        self.delayMinWeeks = delayMinWeeks
        self.delayMaxWeeks = delayMaxWeeks
        self.title = title
        self.logNote = logNote
        self.effects = effects
        self.nutrition = nutrition
        self.addFlags = addFlags
        self.fatalChance = fatalChance
        self.fatalReason = fatalReason
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        delayMinWeeks = try c.decodeIfPresent(Int.self, forKey: .delayMinWeeks) ?? 6
        delayMaxWeeks = try c.decodeIfPresent(Int.self, forKey: .delayMaxWeeks) ?? 18
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "Отголосок прошлого"
        logNote = try c.decodeIfPresent(String.self, forKey: .logNote) ?? title
        effects = try c.decodeIfPresent([String: Int].self, forKey: .effects) ?? [:]
        nutrition = try c.decodeIfPresent(NutritionDelta.self, forKey: .nutrition)
        addFlags = try c.decodeIfPresent([String].self, forKey: .addFlags) ?? []
        fatalChance = try c.decodeIfPresent(Double.self, forKey: .fatalChance) ?? 0
        fatalReason = try c.decodeIfPresent(String.self, forKey: .fatalReason) ?? ""
    }
}

struct WeekChoice: Codable, Identifiable, Equatable {
    let id: String
    let stage: String
    let category: String
    let minAge: Int
    let maxAge: Int
    let title: String
    let proText: String
    let conText: String
    let effects: [String: Int]
    let nutrition: NutritionDelta?
    let weight: Double
    let important: Bool
    let requiredStats: [String: StatRangeRule]
    let requiredFlags: [String]
    let forbidFlags: [String]
    let addFlags: [String]
    let removeFlags: [String]
    let fatalChance: Double
    let fatalReason: String
    let logNote: String
    let echo: EchoTemplate?
    let altOutcome: String
    let shadowDelta: Double
    let grantRelic: String

    enum CodingKeys: String, CodingKey {
        case id, stage, category
        case minAge = "min_age"
        case maxAge = "max_age"
        case title
        case proText = "pro_text"
        case conText = "con_text"
        case effects, nutrition, weight, important
        case requiredStats = "required_stats"
        case requiredFlags = "required_flags"
        case forbidFlags = "forbid_flags"
        case addFlags = "add_flags"
        case removeFlags = "remove_flags"
        case fatalChance = "fatal_chance"
        case fatalReason = "fatal_reason"
        case logNote = "log_note"
        case echo
        case altOutcome = "alt_outcome"
        case shadowDelta = "shadow_delta"
        case grantRelic = "grant_relic"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        stage = try c.decode(String.self, forKey: .stage)
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? "daily"
        minAge = try c.decodeIfPresent(Int.self, forKey: .minAge) ?? 0
        maxAge = try c.decodeIfPresent(Int.self, forKey: .maxAge) ?? 100
        title = try c.decode(String.self, forKey: .title)
        proText = try c.decodeIfPresent(String.self, forKey: .proText) ?? ""
        conText = try c.decodeIfPresent(String.self, forKey: .conText) ?? ""
        effects = try c.decodeIfPresent([String: Int].self, forKey: .effects) ?? [:]
        nutrition = try c.decodeIfPresent(NutritionDelta.self, forKey: .nutrition)
        weight = max(0.1, try c.decodeIfPresent(Double.self, forKey: .weight) ?? 1.0)
        important = try c.decodeIfPresent(Bool.self, forKey: .important) ?? false
        requiredStats = try c.decodeIfPresent([String: StatRangeRule].self, forKey: .requiredStats) ?? [:]
        requiredFlags = try c.decodeIfPresent([String].self, forKey: .requiredFlags) ?? []
        forbidFlags = try c.decodeIfPresent([String].self, forKey: .forbidFlags) ?? []
        addFlags = try c.decodeIfPresent([String].self, forKey: .addFlags) ?? []
        removeFlags = try c.decodeIfPresent([String].self, forKey: .removeFlags) ?? []
        fatalChance = min(max(try c.decodeIfPresent(Double.self, forKey: .fatalChance) ?? 0.0, 0.0), 1.0)
        fatalReason = try c.decodeIfPresent(String.self, forKey: .fatalReason) ?? ""
        logNote = try c.decodeIfPresent(String.self, forKey: .logNote) ?? title
        echo = try c.decodeIfPresent(EchoTemplate.self, forKey: .echo)
        altOutcome = try c.decodeIfPresent(String.self, forKey: .altOutcome) ?? ""
        shadowDelta = try c.decodeIfPresent(Double.self, forKey: .shadowDelta) ?? 0.0
        grantRelic = try c.decodeIfPresent(String.self, forKey: .grantRelic) ?? ""
    }

    var isFood: Bool { category == "food" }
    var hasEcho: Bool { echo != nil }
    var isHeavy: Bool { hasEcho || fatalChance > 0.0 || category == "risk" || category == "crisis" || !addFlags.isEmpty }
    var isImportant: Bool { important || isHeavy }

    var categoryLabel: String {
        switch category {
        case "food": return "Еда"
        case "health": return "Здоровье"
        case "study": return "Учёба"
        case "work": return "Работа"
        case "family": return "Семья"
        case "social": return "Общение"
        case "bonds": return "Связи"
        case "money": return "Деньги"
        case "morality": return "Мораль"
        case "mind": return "Рассудок"
        case "risk": return "Риск"
        case "crisis": return "Кризис"
        default: return "Быт"
        }
    }

    var categorySymbol: String {
        switch category {
        case "food": return "fork.knife"
        case "health": return "heart.fill"
        case "study": return "book.fill"
        case "work": return "briefcase.fill"
        case "family", "social", "bonds": return "person.2.fill"
        case "money": return "dollarsign.circle.fill"
        case "morality": return "scale.3d"
        case "mind": return "brain.head.profile"
        case "risk", "crisis": return "exclamationmark.triangle.fill"
        default: return "clock.fill"
        }
    }

    var contrastGroup: String {
        if category == "risk" || category == "money" { return "gain_risk" }
        if category == "food" || category == "health" { return "body_care" }
        if category == "morality" || category == "family" || category == "bonds" || category == "social" { return "people_ethics" }
        if category == "work" || category == "study" { return "growth_career" }
        return "daily_mind"
    }

    var foodTags: [String] {
        guard let nut = nutrition else { return [] }
        var tags: [String] = []
        if abs(nut.heightBonusCm) >= 0.02 {
            tags.append(nut.heightBonusCm > 0 ? "Рост +" : "Рост −")
        }
        if abs(nut.weightDeltaKg) >= 0.05 {
            tags.append(nut.weightDeltaKg > 0 ? "Вес +" : "Вес −")
        }
        if abs(nut.successBonus) >= 0.005 {
            tags.append(nut.successBonus > 0 ? "Успех +" : "Успех −")
        }
        return tags
    }

    var affectedStatKeys: [StatKey] {
        StatKey.allCases.filter { (effects[$0.rawValue] ?? 0) != 0 }
    }
}

struct ScheduledEcho: Codable, Equatable {
    let dueWeek: Int
    let source: String
    let title: String
    let logNote: String
    let effects: [String: Int]
    let nutrition: NutritionDelta?
    let addFlags: [String]
    let fatalChance: Double
    let fatalReason: String
}

struct NutritionState: Codable, Equatable {
    var heightCm: Double = AppConstants.startHeightCm
    var weightKg: Double = AppConstants.startWeightKg
    var bmi: Double = 13.6
    var geneticPotentialCm: Double = AppConstants.defaultGeneticCm
    var growthEndAge: Int = 20
    var malnutritionPenaltyCm: Double = 0.0
    var nutritionHeightBonusCm: Double = 0.0
    var elderShrinkCm: Double = 0.0
    var successBonusAccum: Double = 0.0
    var relicSuccessBonus: Double = 0.0
    var nutritionHistory: [Double] = [65.0, 65.0, 65.0, 65.0]
    var nutritionQuality: Double = 65.0
    var successModifier: Double = 1.0
    var lowNutritionStreak: Int = 0
    var lastEchoWeek: Int = -100

    enum CodingKeys: String, CodingKey {
        case heightCm, weightKg, bmi, geneticPotentialCm, growthEndAge
        case malnutritionPenaltyCm, nutritionHeightBonusCm, elderShrinkCm
        case successBonusAccum, relicSuccessBonus, nutritionHistory
        case nutritionQuality, successModifier, lowNutritionStreak, lastEchoWeek
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        heightCm = try c.decodeIfPresent(Double.self, forKey: .heightCm) ?? AppConstants.startHeightCm
        weightKg = try c.decodeIfPresent(Double.self, forKey: .weightKg) ?? AppConstants.startWeightKg
        bmi = try c.decodeIfPresent(Double.self, forKey: .bmi) ?? 13.6
        geneticPotentialCm = try c.decodeIfPresent(Double.self, forKey: .geneticPotentialCm) ?? AppConstants.defaultGeneticCm
        growthEndAge = try c.decodeIfPresent(Int.self, forKey: .growthEndAge) ?? 20
        malnutritionPenaltyCm = try c.decodeIfPresent(Double.self, forKey: .malnutritionPenaltyCm) ?? 0.0
        nutritionHeightBonusCm = try c.decodeIfPresent(Double.self, forKey: .nutritionHeightBonusCm) ?? 0.0
        elderShrinkCm = try c.decodeIfPresent(Double.self, forKey: .elderShrinkCm) ?? 0.0
        successBonusAccum = try c.decodeIfPresent(Double.self, forKey: .successBonusAccum) ?? 0.0
        relicSuccessBonus = try c.decodeIfPresent(Double.self, forKey: .relicSuccessBonus) ?? 0.0
        nutritionHistory = try c.decodeIfPresent([Double].self, forKey: .nutritionHistory) ?? [65.0, 65.0, 65.0, 65.0]
        nutritionQuality = try c.decodeIfPresent(Double.self, forKey: .nutritionQuality) ?? 65.0
        successModifier = try c.decodeIfPresent(Double.self, forKey: .successModifier) ?? 1.0
        lowNutritionStreak = try c.decodeIfPresent(Int.self, forKey: .lowNutritionStreak) ?? 0
        lastEchoWeek = try c.decodeIfPresent(Int.self, forKey: .lastEchoWeek) ?? -100
    }

    func bmiLabel(age: Int) -> String {
        if age < 14 { return "Рост по возрасту" }
        if bmi < 18.5 { return "Дефицит веса" }
        if bmi <= 24.9 { return "Норма" }
        if bmi <= 29.9 { return "Лишний вес" }
        return "Ожирение"
    }

    var summaryLine: String {
        String(
            format: "Рост: %d см | Вес: %.1f кг | Питание: %d%% | Успех: x%.2f",
            Int(heightCm.rounded()),
            weightKg,
            Int(nutritionQuality.rounded()),
            successModifier
        )
    }
}

struct EndingItem: Codable, Identifiable, Equatable {
    let id: String
    let order: Int
    let title: String
    let subtitle: String
    let text: String
    let textChildhood: String?
    let textYouth: String?
    let textAdult: String?
    let hint: String
    let tone: String
    let bg: String
    let sfx: String

    enum CodingKeys: String, CodingKey {
        case id, order, title, subtitle, text
        case textChildhood = "text_childhood"
        case textYouth = "text_youth"
        case textAdult = "text_adult"
        case hint, tone, bg, sfx
    }

    var isGood: Bool { tone == "good" }

    func resolvedText(for age: Int) -> String {
        if id == "early_death" {
            if age < 12, let t = textChildhood { return t }
            if age < 18, let t = textYouth { return t }
            if let t = textAdult { return t }
        }
        return text
    }
}

struct DecisionLogEntry: Codable, Identifiable, Equatable {
    let id: UUID
    let age: Int
    let week: Int
    let stage: LifeStage
    let title: String
    let category: String
    let isHeavy: Bool
    let isEcho: Bool
    let isDream: Bool
    let delta: [String: Int]
    let qualityDelta: Double
    let weightDeltaKg: Double
    let setFlags: [String]
    let consequenceNote: String

    enum CodingKeys: String, CodingKey {
        case id, age, week, stage, title, category, isHeavy, isEcho, isDream
        case delta, qualityDelta, weightDeltaKg, setFlags, consequenceNote
    }

    init(
        id: UUID = UUID(),
        age: Int,
        week: Int,
        stage: LifeStage,
        title: String,
        category: String,
        isHeavy: Bool,
        isEcho: Bool,
        isDream: Bool = false,
        delta: [String: Int],
        qualityDelta: Double,
        weightDeltaKg: Double,
        setFlags: [String],
        consequenceNote: String
    ) {
        self.id = id
        self.age = age
        self.week = week
        self.stage = stage
        self.title = title
        self.category = category
        self.isHeavy = isHeavy
        self.isEcho = isEcho
        self.isDream = isDream
        self.delta = delta
        self.qualityDelta = qualityDelta
        self.weightDeltaKg = weightDeltaKg
        self.setFlags = setFlags
        self.consequenceNote = consequenceNote
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        age = try c.decodeIfPresent(Int.self, forKey: .age) ?? 0
        week = try c.decodeIfPresent(Int.self, forKey: .week) ?? 1
        stage = try c.decodeIfPresent(LifeStage.self, forKey: .stage) ?? .infant
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? "daily"
        isHeavy = try c.decodeIfPresent(Bool.self, forKey: .isHeavy) ?? false
        isEcho = try c.decodeIfPresent(Bool.self, forKey: .isEcho) ?? false
        isDream = try c.decodeIfPresent(Bool.self, forKey: .isDream) ?? false
        delta = try c.decodeIfPresent([String: Int].self, forKey: .delta) ?? [:]
        qualityDelta = try c.decodeIfPresent(Double.self, forKey: .qualityDelta) ?? 0.0
        weightDeltaKg = try c.decodeIfPresent(Double.self, forKey: .weightDeltaKg) ?? 0.0
        setFlags = try c.decodeIfPresent([String].self, forKey: .setFlags) ?? []
        consequenceNote = try c.decodeIfPresent(String.self, forKey: .consequenceNote) ?? ""
    }
}

// MARK: - v1.5.0 Models (Missed Branches, Shadow Dreams, Relics, Crises)

struct MissedTurnRecord: Codable, Equatable, Identifiable {
    var id: String { "\(age)_\(missedID)" }
    let age: Int
    let chosenTitle: String
    let missedID: String
    let missedTitle: String
    let altOutcome: String
    let priority: Int
    let effectSum: Int

    var endingText: String {
        let base = "В \(age) лет вы выбрали «\(chosenTitle)», отказавшись от «\(missedTitle)»."
        let tail = altOutcome.trimmingCharacters(in: .whitespacesAndNewlines)
        return tail.isEmpty ? base : "\(base) \(tail)"
    }
}

struct DreamBranch: Codable, Equatable {
    let text: String
    let logText: String
    let shadowDelta: Double
    let effects: [String: Int]
    let addFlag: String
    let grantRelic: String

    enum CodingKeys: String, CodingKey {
        case text
        case logText = "log_text"
        case shadowDelta = "shadow_delta"
        case effects
        case addFlag = "add_flag"
        case grantRelic = "grant_relic"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        text = try c.decode(String.self, forKey: .text)
        logText = try c.decodeIfPresent(String.self, forKey: .logText) ?? "Сон: \(text)"
        shadowDelta = try c.decodeIfPresent(Double.self, forKey: .shadowDelta) ?? 0.0
        effects = try c.decodeIfPresent([String: Int].self, forKey: .effects) ?? [:]
        addFlag = try c.decodeIfPresent(String.self, forKey: .addFlag) ?? ""
        grantRelic = try c.decodeIfPresent(String.self, forKey: .grantRelic) ?? ""
    }
}

struct DreamEvent: Codable, Equatable, Identifiable {
    let id: String
    let minAge: Int
    let maxAge: Int
    let minShadow: Double
    let prompt: String
    let left: DreamBranch
    let right: DreamBranch

    enum CodingKeys: String, CodingKey {
        case id
        case minAge = "min_age"
        case maxAge = "max_age"
        case minShadow = "min_shadow"
        case prompt, left, right
    }
}

struct RelicModifiers: Codable, Equatable {
    let successBonus: Double
    let mindLossMult: Double
    let shadowGainMult: Double
    let goodEchoChanceBonus: Double

    enum CodingKeys: String, CodingKey {
        case successBonus = "success_bonus"
        case mindLossMult = "mind_loss_mult"
        case shadowGainMult = "shadow_gain_mult"
        case goodEchoChanceBonus = "good_echo_chance_bonus"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        successBonus = try c.decodeIfPresent(Double.self, forKey: .successBonus) ?? 0.0
        mindLossMult = try c.decodeIfPresent(Double.self, forKey: .mindLossMult) ?? 1.0
        shadowGainMult = try c.decodeIfPresent(Double.self, forKey: .shadowGainMult) ?? 1.0
        goodEchoChanceBonus = try c.decodeIfPresent(Double.self, forKey: .goodEchoChanceBonus) ?? 0.0
    }
}

struct RelicDef: Codable, Equatable, Identifiable {
    let id: String
    let name: String
    let icon: String
    let description: String
    let passiveText: String
    let modifiers: RelicModifiers

    enum CodingKeys: String, CodingKey {
        case id, name, icon, description
        case passiveText = "passive_text"
        case modifiers
    }
}

struct EquippedRelic: Codable, Equatable, Identifiable {
    let id: String
    let inherited: Bool
    let parentGeneration: Int
    let parentDeathAge: Int

    var lineageLine: String? {
        guard inherited else { return nil }
        return "Принадлежала родителю (Пок. \(parentGeneration)), умершему в \(parentDeathAge) лет."
    }
}

struct CrisisBranch: Codable, Equatable, Identifiable {
    let id: String
    let title: String
    let proText: String
    let conText: String
    let effects: [String: Int]
    let shadowDelta: Double
    let altOutcome: String
    let logNote: String
    let addFlags: [String]
    let grantRelic: String

    enum CodingKeys: String, CodingKey {
        case id, title
        case proText = "pro_text"
        case conText = "con_text"
        case effects
        case shadowDelta = "shadow_delta"
        case altOutcome = "alt_outcome"
        case logNote = "log_note"
        case addFlags = "add_flags"
        case grantRelic = "grant_relic"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        proText = try c.decodeIfPresent(String.self, forKey: .proText) ?? ""
        conText = try c.decodeIfPresent(String.self, forKey: .conText) ?? ""
        effects = try c.decodeIfPresent([String: Int].self, forKey: .effects) ?? [:]
        shadowDelta = try c.decodeIfPresent(Double.self, forKey: .shadowDelta) ?? 0.0
        altOutcome = try c.decodeIfPresent(String.self, forKey: .altOutcome) ?? ""
        logNote = try c.decodeIfPresent(String.self, forKey: .logNote) ?? "Кризис: \(title)"
        addFlags = try c.decodeIfPresent([String].self, forKey: .addFlags) ?? []
        grantRelic = try c.decodeIfPresent(String.self, forKey: .grantRelic) ?? ""
    }

    var affectedStatKeys: [StatKey] {
        StatKey.allCases.filter { (effects[$0.rawValue] ?? 0) != 0 }
    }
}

struct CrisisEvent: Codable, Equatable, Identifiable {
    let id: String
    let scope: String
    let minAge: Int
    let maxAge: Int
    let title: String
    let prompt: String
    let left: CrisisBranch
    let right: CrisisBranch

    enum CodingKeys: String, CodingKey {
        case id, scope
        case minAge = "min_age"
        case maxAge = "max_age"
        case title, prompt, left, right
    }
}

struct GameState: Codable, Equatable {
    static var defaultStats: [String: Int] {
        Dictionary(uniqueKeysWithValues: StatKey.allCases.map { ($0.rawValue, $0.startValue) })
    }

    var age: Int = 0
    var week: Int = 1
    var totalWeeks: Int = 0
    var generation: Int = 1
    var isFastMode: Bool = false
    var stage: LifeStage = .infant
    var stats: [String: Int] = GameState.defaultStats
    var flags: Set<String> = []
    var nutrition: NutritionState = NutritionState()
    var history: [DecisionLogEntry] = []
    var yearlyHistory: [YearlyHistoryPoint] = []
    var currentWeekPoolIDs: [String] = []
    var currentChoiceIDs: [String] = []
    var recentChoiceIDs: [String] = []
    var lastWeekIDs: [String] = []
    var weeksSinceFood: Int = 0
    var delayedEchoes: [ScheduledEcho] = []
    var echoesSurvivedRun: Int = 0
    var highNutritionYearsStreak: Int = 0
    var isGameOver: Bool = false
    var currentEndingID: String = ""
    var deathCause: String = ""
    var deathCauseText: String = ""
    // v1.5.0 fields (shadowScore is strictly hidden from UI)
    var missedTurns: [MissedTurnRecord] = []
    var shadowScore: Double = 0.0
    var seenDreamIDs: [String] = []
    var lastDreamAge: Int = -10
    var triggeredDreamMilestones: [Int] = []
    var activeDream: DreamEvent? = nil
    var pendingDream: DreamEvent? = nil
    var equippedRelics: [EquippedRelic] = []
    var pendingRelicID: String = ""
    var lastCrisisAge: Int = -10
    var seenCrisisIDs: [String] = []
    var activeCrisis: CrisisEvent? = nil

    enum CodingKeys: String, CodingKey {
        case age, week, totalWeeks, generation, isFastMode, stage, stats, flags
        case nutrition, history, yearlyHistory
        case currentWeekPoolIDs, currentChoiceIDs, recentChoiceIDs, lastWeekIDs
        case weeksSinceFood, delayedEchoes, echoesSurvivedRun, highNutritionYearsStreak
        case isGameOver, currentEndingID, deathCause, deathCauseText
        case missedTurns, shadowScore, seenDreamIDs, lastDreamAge, triggeredDreamMilestones
        case activeDream, pendingDream, equippedRelics, pendingRelicID
        case lastCrisisAge, seenCrisisIDs, activeCrisis
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        age = max(0, try c.decodeIfPresent(Int.self, forKey: .age) ?? 0)
        week = min(max(try c.decodeIfPresent(Int.self, forKey: .week) ?? 1, 1), AppConstants.normalWeeksPerYear)
        totalWeeks = max(0, try c.decodeIfPresent(Int.self, forKey: .totalWeeks) ?? 0)
        generation = max(1, try c.decodeIfPresent(Int.self, forKey: .generation) ?? 1)
        isFastMode = try c.decodeIfPresent(Bool.self, forKey: .isFastMode) ?? false
        stage = try c.decodeIfPresent(LifeStage.self, forKey: .stage) ?? LifeStage.forAge(age)

        let decodedStats = try c.decodeIfPresent([String: Int].self, forKey: .stats) ?? Self.defaultStats
        var mergedStats = Self.defaultStats
        for key in StatKey.allCases {
            if let val = decodedStats[key.rawValue] {
                mergedStats[key.rawValue] = min(max(val, 0), 100)
            }
        }
        stats = mergedStats

        flags = try c.decodeIfPresent(Set<String>.self, forKey: .flags) ?? []
        nutrition = try c.decodeIfPresent(NutritionState.self, forKey: .nutrition) ?? NutritionState()
        history = try c.decodeIfPresent([DecisionLogEntry].self, forKey: .history) ?? []
        yearlyHistory = try c.decodeIfPresent([YearlyHistoryPoint].self, forKey: .yearlyHistory) ?? []
        currentWeekPoolIDs = try c.decodeIfPresent([String].self, forKey: .currentWeekPoolIDs) ?? []
        currentChoiceIDs = try c.decodeIfPresent([String].self, forKey: .currentChoiceIDs) ?? []
        recentChoiceIDs = try c.decodeIfPresent([String].self, forKey: .recentChoiceIDs) ?? []
        lastWeekIDs = try c.decodeIfPresent([String].self, forKey: .lastWeekIDs) ?? []
        weeksSinceFood = max(0, try c.decodeIfPresent(Int.self, forKey: .weeksSinceFood) ?? 0)
        delayedEchoes = try c.decodeIfPresent([ScheduledEcho].self, forKey: .delayedEchoes) ?? []
        echoesSurvivedRun = max(0, try c.decodeIfPresent(Int.self, forKey: .echoesSurvivedRun) ?? 0)
        highNutritionYearsStreak = max(0, try c.decodeIfPresent(Int.self, forKey: .highNutritionYearsStreak) ?? 0)
        isGameOver = try c.decodeIfPresent(Bool.self, forKey: .isGameOver) ?? false
        currentEndingID = try c.decodeIfPresent(String.self, forKey: .currentEndingID) ?? ""
        deathCause = try c.decodeIfPresent(String.self, forKey: .deathCause) ?? ""
        deathCauseText = try c.decodeIfPresent(String.self, forKey: .deathCauseText) ?? ""
        missedTurns = try c.decodeIfPresent([MissedTurnRecord].self, forKey: .missedTurns) ?? []
        shadowScore = min(max(try c.decodeIfPresent(Double.self, forKey: .shadowScore) ?? 0.0, 0.0), 100.0)
        seenDreamIDs = try c.decodeIfPresent([String].self, forKey: .seenDreamIDs) ?? []
        lastDreamAge = try c.decodeIfPresent(Int.self, forKey: .lastDreamAge) ?? -10
        triggeredDreamMilestones = try c.decodeIfPresent([Int].self, forKey: .triggeredDreamMilestones) ?? []
        activeDream = try c.decodeIfPresent(DreamEvent.self, forKey: .activeDream)
        pendingDream = try c.decodeIfPresent(DreamEvent.self, forKey: .pendingDream)
        equippedRelics = try c.decodeIfPresent([EquippedRelic].self, forKey: .equippedRelics) ?? []
        pendingRelicID = try c.decodeIfPresent(String.self, forKey: .pendingRelicID) ?? ""
        lastCrisisAge = try c.decodeIfPresent(Int.self, forKey: .lastCrisisAge) ?? -10
        seenCrisisIDs = try c.decodeIfPresent([String].self, forKey: .seenCrisisIDs) ?? []
        activeCrisis = try c.decodeIfPresent(CrisisEvent.self, forKey: .activeCrisis)
    }

    func statValue(_ key: StatKey) -> Int {
        stats[key.rawValue] ?? 0
    }
}

struct EchoAlert: Identifiable, Equatable {
    let id: UUID = UUID()
    let title: String
    let body: String
    let deltasLine: String
}

struct TooltipContext: Identifiable, Equatable {
    let id: String
    let iconSystemName: String
    let title: String
    let valueText: String
    let valueColorHex: UInt32
    let subtitle: String
    let descriptionText: String
    let effectText: String
    var relicID: String? = nil
}

struct UpdateInfo: Identifiable, Equatable {
    let id: String
    let version: String
    let changelog: String
    let downloadURL: String
}
