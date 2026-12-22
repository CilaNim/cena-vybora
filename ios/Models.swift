// The Cost — Data Models, Palettes & State Schema (v1.2.0)

import SwiftUI

enum AppConstants {
    static let appName = "The Cost"
    static let version = "1.2.0"
    static let minMonth: Double = -9
    static let maxMonth: Double = 936
    static let prisonStart = 420
    static let prisonEnd = 540
    static let theftStart = 420
    static let theftEnd = 444
    static let autoAgingMonth = 600
    static let retirementMonth = 780
}

struct RGBColor: Codable, Equatable {
    let r: Double, g: Double, b: Double
    init(hex: UInt32) {
        r = Double((hex >> 16) & 0xFF) / 255.0
        g = Double((hex >> 8) & 0xFF) / 255.0
        b = Double(hex & 0xFF) / 255.0
    }
    init(r: Double, g: Double, b: Double) { self.r = r; self.g = g; self.b = b }
    var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: 1.0) }
    func opacity(_ a: Double) -> Color { Color(.sRGB, red: r, green: g, blue: b, opacity: a) }
    static func lerp(_ a: RGBColor, _ b: RGBColor, t: Double) -> RGBColor {
        let k = min(max(t, 0.0), 1.0)
        return RGBColor(r: a.r + (b.r - a.r) * k, g: a.g + (b.g - a.g) * k, b: a.b + (b.b - a.b) * k)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255.0, green: Double((hex >> 8) & 0xFF) / 255.0, blue: Double(hex & 0xFF) / 255.0, opacity: opacity)
    }
}

enum AppPalette {
    static let skinHex: [UInt32] = [0xF7DFC4, 0xEBC39E, 0xD49E72, 0xA96F45, 0x6B4226]
    static let skinNames = ["Светлый", "Тёплый", "Оливковый", "Смуглый", "Тёмный"]
    static let hairHex: [UInt32] = [0x1F1D1A, 0x4A3525, 0x8C6239, 0xC69C6D, 0xA54B2A]
    static let hairNames = ["Чёрные", "Каштановые", "Русые", "Светлые", "Рыжие"]
    static let grayPartialHex: UInt32 = 0x9FA3A7, grayFullHex: UInt32 = 0xE2E5E7
    static let bgWombChild = RGBColor(hex: 0xF4F1EA), bgYouthAdult = RGBColor(hex: 0xE8EEF2)
    static let bgMiddle = RGBColor(hex: 0xEDE7DC), bgRetirement = RGBColor(hex: 0xE5D8CC)
    static let bgPrison = RGBColor(hex: 0x2C3238)
    static let prisonBarsHex: UInt32 = 0x181C20, glassesFrameHex: UInt32 = 0x22252A
    static let strictParentHex: UInt32 = 0x3B424C, creativeAccentHex: UInt32 = 0xC85A32
    static let theftOutfitHex: UInt32 = 0x22252A, prisonUniformHex: UInt32 = 0xD97724
    static let groundHex: UInt32 = 0x5C636A, outlineHex: UInt32 = 0x22252A
    static let casualPantsHex: UInt32 = 0x3A424D, childShirtHex: UInt32 = 0x6E8898
    static let casualShirtMaleHex: UInt32 = 0x4E6E81, casualShirtFemaleHex: UInt32 = 0x8F5E6A
    static let retirementWoodHex: UInt32 = 0x7A5438, sunDiskHex: UInt32 = 0xE3B27D, ringGoldHex: UInt32 = 0xD9B44A
}

enum Gender: String, Codable, CaseIterable, Identifiable {
    case male, female
    var id: String { rawValue }
    var title: String { self == .male ? "Мужчина" : "Женщина" }
    var presetNames: [String] { self == .male ? ["Алексей", "Марк"] : ["Анна", "Елена"] }
    var marryActionTitle: String { self == .male ? "Жениться" : "Выйти замуж" }
    var singleLabel: String { self == .male ? "Холост" : "Не замужем" }
    var adultHeight: Double { self == .male ? 162 : 152 }
    var elderHeight: Double { self == .male ? 155 : 146 }
}

enum Country: String, Codable, CaseIterable, Identifiable {
    case easterneurope, usa, japan, germany, brazil, egypt
    var id: String { rawValue }
    var title: String {
        switch self {
        case .easterneurope: "Восточная Европа"; case .usa: "США"; case .japan: "Япония"
        case .germany: "Германия"; case .brazil: "Бразилия"; case .egypt: "Египет"
        }
    }
}

enum ParentsType: String, Codable, CaseIterable, Identifiable {
    case full, single, strict, creative
    var id: String { rawValue }
    var title: String {
        switch self {
        case .full: "Полная семья"; case .single: "Один родитель"
        case .strict: "Строгая семья"; case .creative: "Творческая семья"
        }
    }
}

enum Hobby: String, Codable, CaseIterable, Identifiable {
    case sport, art, coding, reading, street
    var id: String { rawValue }
    var title: String {
        switch self {
        case .sport: "Спорт"; case .art: "Рисование / музыка"; case .coding: "Программирование"
        case .reading: "Чтение / наука"; case .street: "Уличные тусовки"
        }
    }
    var propHex: UInt32 {
        switch self {
        case .sport: 0xD96B27; case .art: 0x8A5A3B; case .coding: 0x2B303A
        case .reading: 0x4A6FA5; case .street: 0x3A424D
        }
    }
}

enum University: String, Codable, CaseIterable, Identifiable {
    case elite, tech, work, army
    var id: String { rawValue }
    var title: String {
        switch self {
        case .elite: "Престижный университет"; case .tech: "IT-колледж / Творческая академия"
        case .work: "Без университета (ранняя работа)"; case .army: "Служба / Охрана порядка"
        }
    }
    var availableJobs: [Job] {
        switch self {
        case .elite: [.doctor, .architect, .entrepreneur]; case .tech: [.programmer, .musician]
        case .work: [.builder, .driver, .chef]; case .army: [.police, .teacher]
        }
    }
}

enum JobBranch: String, Codable, CaseIterable, Identifiable {
    case branchA, branchB
    var id: String { rawValue }
}

struct JobMeta {
    let title: String
    let outfit: UInt32
    let secondary: UInt32
    let branchA: String
    let branchB: String
    let accentA: UInt32
    let accentB: UInt32
    let glassesA: Bool
    let glassesB: Bool
}

enum Job: String, Codable, CaseIterable, Identifiable {
    case doctor, programmer, architect, chef, teacher, builder, entrepreneur, musician, police, driver
    var id: String { rawValue }

    var meta: JobMeta {
        switch self {
        case .doctor: JobMeta(title: "Врач", outfit: 0xF7F9FA, secondary: 0x2C2C2C, branchA: "Хирург", branchB: "Главврач", accentA: 0x2E7D87, accentB: 0x1F2933, glassesA: false, glassesB: false)
        case .programmer: JobMeta(title: "Программист", outfit: 0x3D4C5A, secondary: 0x8A95A5, branchA: "Тимлид", branchB: "Инди-разработчик", accentA: 0x3D4C5A, accentB: 0x2B6E63, glassesA: true, glassesB: false)
        case .architect: JobMeta(title: "Архитектор", outfit: 0x4E4A46, secondary: 0xD9D2C5, branchA: "Урбанист", branchB: "Главный архитектор", accentA: 0x4E4A46, accentB: 0x4E4A46, glassesA: false, glassesB: false)
        case .chef: JobMeta(title: "Повар", outfit: 0xFFFFFF, secondary: 0x2C2C2C, branchA: "Шеф-повар", branchB: "Владелец кафе", accentA: 0xFFFFFF, accentB: 0x8A4F2B, glassesA: false, glassesB: false)
        case .teacher: JobMeta(title: "Учитель", outfit: 0x6B5B4B, secondary: 0x3C5E8A, branchA: "Завуч / Директор", branchB: "Автор учебников", accentA: 0x6B5B4B, accentB: 0x6B5B4B, glassesA: true, glassesB: false)
        case .builder: JobMeta(title: "Строитель", outfit: 0xE07A22, secondary: 0xF2C12E, branchA: "Прораб", branchB: "Подрядчик", accentA: 0xE07A22, accentB: 0xE07A22, glassesA: false, glassesB: false)
        case .entrepreneur: JobMeta(title: "Предприниматель", outfit: 0x1F2933, secondary: 0x11151A, branchA: "Основатель сети", branchB: "Инвестор", accentA: 0x9E2A2B, accentB: 0x1F2933, glassesA: false, glassesB: true)
        case .musician: JobMeta(title: "Музыкант", outfit: 0x5E3A43, secondary: 0xB57A45, branchA: "Продюсер", branchB: "Преподаватель музыки", accentA: 0x5E3A43, accentB: 0x5E3A43, glassesA: false, glassesB: false)
        case .police: JobMeta(title: "Полицейский", outfit: 0x243447, secondary: 0x2C2C2C, branchA: "Детектив", branchB: "Командир отдела", accentA: 0x4A4A4A, accentB: 0x243447, glassesA: false, glassesB: false)
        case .driver: JobMeta(title: "Водитель", outfit: 0x4A5568, secondary: 0x2C2C2C, branchA: "Дальнобойщик", branchB: "Владелец автопарка", accentA: 0x2D3748, accentB: 0x4A5568, glassesA: false, glassesB: false)
        }
    }

    var title: String { meta.title }
    var outfitHex: UInt32 { meta.outfit }
    func branchTitle(_ branch: JobBranch) -> String { branch == .branchA ? meta.branchA : meta.branchB }
    func branchAccentHex(_ branch: JobBranch) -> UInt32 { branch == .branchA ? meta.accentA : meta.accentB }
    func branchGrantsGlasses(_ branch: JobBranch) -> Bool { branch == .branchA ? meta.glassesA : meta.glassesB }
}

struct SpouseOption: Identifiable, Equatable {
    let id: String, name: String, description: String, colorHex: UInt32, trait: String, partnerGender: Gender

    static let femaleCandidates: [SpouseOption] = [
        SpouseOption(id: "sofia", name: "София", description: "Заботливая и спокойная", colorHex: 0x6D8B74, trait: "Гармония", partnerGender: .female),
        SpouseOption(id: "victoria", name: "Виктория", description: "Амбициозная и яркая", colorHex: 0xA64253, trait: "Карьера", partnerGender: .female),
        SpouseOption(id: "daria", name: "Дарья", description: "Творческая и спонтанная", colorHex: 0xD98C45, trait: "Свобода", partnerGender: .female)
    ]
    static let maleCandidates: [SpouseOption] = [
        SpouseOption(id: "dmitry", name: "Дмитрий", description: "Надёжный и рассудительный", colorHex: 0x3E5C76, trait: "Опора", partnerGender: .male),
        SpouseOption(id: "artem", name: "Артём", description: "Амбициозный и решительный", colorHex: 0x2F3640, trait: "Лидер", partnerGender: .male),
        SpouseOption(id: "ilya", name: "Илья", description: "Творческий и лёгкий", colorHex: 0x8D6E63, trait: "Творчество", partnerGender: .male)
    ]
    static func candidates(for gender: Gender) -> [SpouseOption] { gender == .male ? femaleCandidates : maleCandidates }
}

enum ChildNamePresets {
    static func options(forChildIndex index: Int) -> [String] { index == 0 ? ["Максим", "Мария"] : ["Лев", "Алиса"] }
}

enum CrimePath: String, Codable, CaseIterable, Identifiable {
    case honest, theft, major
    var id: String { rawValue }
    var title: String {
        switch self {
        case .honest: "Честный путь"
        case .theft: "Кража / Мошенничество"
        case .major: "Тяжкое преступление"
        }
    }
    var subtitle: String {
        switch self {
        case .honest: "Стандартный путь до пенсии"
        case .theft: "Штраф, 2 года без работы и восстановление"
        case .major: "Заключение на 10 лет"
        }
    }
}

struct ChapterDot: Identifiable, Equatable {
    let month: Double, title: String
    var id: Double { month }
    static let all: [ChapterDot] = [
        .init(month: -9, title: "Старт"), .init(month: 120, title: "10 л."), .init(month: 216, title: "18 л."),
        .init(month: 264, title: "22 г."), .init(month: 324, title: "27 л."), .init(month: 360, title: "30 л."),
        .init(month: 384, title: "32 г."), .init(month: 420, title: "35 л."), .init(month: 600, title: "50 л."),
        .init(month: 780, title: "65 л."), .init(month: 936, title: "78 л.")
    ]
}

enum ChoicePrompt: Equatable {
    case start, hobby, university, job, marriage, marriageCandidate, childrenCount
    case childNaming(index: Int, total: Int)
    case jobBranch, moral
}

struct DecisionRecord: Codable, Identifiable, Equatable {
    let id: UUID, month: Int, stageTitle: String, value: String
    init(id: UUID = UUID(), month: Int, stageTitle: String, value: String) {
        self.id = id; self.month = month; self.stageTitle = stageTitle; self.value = value
    }
    var ageBadge: String { month <= 0 ? "СРОК \(month + 9) М." : "\(month / 12) Л. \(month % 12) М." }
}

struct GameState: Codable, Equatable {
    var version = AppConstants.version, month: Double = AppConstants.minMonth
    var gender: Gender = .male, playerName = "Алексей"
    var skinIndex = 1, hairIndex = 1, hairStyle = 0, hasBeard = false
    var country: Country = .easterneurope, parents: ParentsType = .full
    var hobby: Hobby = .reading, university: University = .tech
    var job: Job? = nil, jobBranch: JobBranch? = nil
    var married = false, spouseId: String? = nil, spouseName: String? = nil, spouseTrait: String? = nil
    var spouseColorHex: UInt32 = 0x6D8B74
    var childrenCount = 0, childrenNames: [String] = []
    var crimePath: CrimePath = .honest
    var inPrison = false, exPrisoner = false, inTheftRecovery = false, hasRecoveredFromTheft = false
    var hasAutoAging50 = false, wearsGlasses = false
    var pathCode = "V1.2-0001"
    var completedMilestones: [Int] = [], history: [DecisionRecord] = []

    var effectiveGlasses: Bool {
        wearsGlasses || hasAutoAging50 || month >= Double(AppConstants.autoAgingMonth)
            || (job.flatMap { j in jobBranch.map { j.branchGrantsGlasses($0) } } == true && month >= 384)
    }

    var grayLevel: Double {
        month < Double(AppConstants.autoAgingMonth) ? 0.0 : (month < 780 ? 0.45 : 1.0)
    }

    var targetBgRGB: RGBColor {
        if inPrison { return AppPalette.bgPrison }
        if month <= 120 { return AppPalette.bgWombChild }
        if month <= 479 { return AppPalette.bgYouthAdult }
        if month <= 719 { return AppPalette.bgMiddle }
        return AppPalette.bgRetirement
    }

    var counterText: String {
        let m = Int(month.rounded(.down))
        if m <= 0 { return "СРОК: \(max(0, m + 9)) МЕС." }
        if inPrison {
            let s = max(0, min(120, m - AppConstants.prisonStart))
            return "ЗАКЛЮЧЕНИЕ: \(s / 12) ЛЕТ \(s % 12) МЕС."
        }
        return String(format: "ВОЗРАСТ: %02d ЛЕТ %02d МЕС.", m / 12, m % 12)
    }

    var jobDisplayText: String {
        if inPrison { return "Заключение" }
        if inTheftRecovery { return "Восстановление" }
        if exPrisoner { return "На свободе (после срока)" }
        if hasRecoveredFromTheft {
            return job.flatMap { j in jobBranch.map { "\(j.branchTitle($0)) (после восстановления)" } } ?? "Восстановление"
        }
        if let job {
            return jobBranch.flatMap { month >= 384 ? "\(job.title) / \(job.branchTitle($0))" : nil } ?? job.title
        }
        if month < 216 { return month <= 0 ? "До рождения" : (month < 120 ? "Детство" : "Школа") }
        return university.title
    }

    var primaryStatusLine: String { "\(playerName) · \(jobDisplayText) · \(country.title)" }

    var familyStatusLine: String {
        let marriage = (married && spouseName != nil && spouseTrait != nil)
            ? "В браке с \(spouseName!) (\(spouseTrait!))"
            : gender.singleLabel
        let kids = childrenNames.isEmpty ? "Дети: нет" : "Дети: \(childrenNames.joined(separator: ", "))"
        return "\(marriage) · \(kids)"
    }

    var currentSkinRGB: RGBColor { RGBColor(hex: AppPalette.skinHex[max(0, min(AppPalette.skinHex.count - 1, skinIndex))]) }

    var currentHairRGB: RGBColor {
        let base = RGBColor(hex: AppPalette.hairHex[max(0, min(AppPalette.hairHex.count - 1, hairIndex))])
        if grayLevel <= 0 { return base }
        return grayLevel < 1.0 ? RGBColor.lerp(base, RGBColor(hex: AppPalette.grayPartialHex), t: grayLevel) : RGBColor(hex: AppPalette.grayFullHex)
    }

    // Keep chef coat white (#FFFFFF) and entrepreneur suit dark (#1F2933); branch colors apply to apron/tie separately.
    var activeOutfitHex: UInt32 {
        if inPrison { return AppPalette.prisonUniformHex }
        if inTheftRecovery { return AppPalette.theftOutfitHex }
        if month < 264 || job == nil {
            if month < 120 { return AppPalette.childShirtHex }
            return gender == .male ? AppPalette.casualShirtMaleHex : AppPalette.casualShirtFemaleHex
        }
        guard let job else { return AppPalette.casualShirtMaleHex }
        if job == .chef || job == .entrepreneur { return job.outfitHex }
        if let branch = jobBranch, month >= 384 {
            if job == .doctor || (job == .programmer && branch == .branchB) || (job == .police && branch == .branchA) {
                return job.branchAccentHex(branch)
            }
        }
        return job.outfitHex
    }

    static func generatePathCode(seed: Int) -> String { "V1.2-\(abs(seed) % 9000 + 1000)" }
}
