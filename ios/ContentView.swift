// The Cost — Native iPhone SwiftUI Interface (v1.2.0)

import Combine
import SwiftUI

struct ContentView: View {
    @ObservedObject var engine: GameEngine
    @State private var showManualSheet = false
    @State private var showHistorySheet = false
    private let frameTimer = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack(alignment: .bottom) {
            engine.visualBgRGB.color.ignoresSafeArea()
            VStack(spacing: 0) {
                topHUD.padding(.horizontal, 12).padding(.vertical, 6)
                SceneRenderer(engine: engine).frame(maxWidth: .infinity, maxHeight: .infinity).clipped()
                bottomControls.padding(.horizontal, 12).padding(.vertical, 8)
            }
            if let prompt = engine.activePrompt {
                ChoiceBottomSheet(engine: engine, prompt: prompt)
                    .padding(.horizontal, 10).padding(.bottom, 10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onReceive(frameTimer) { engine.tick(at: $0) }
        .animation(.easeOut(duration: 0.22), value: engine.activePrompt)
        .sheet(isPresented: $showManualSheet) { ManualConfigSheet(initialState: engine.state) { engine.applyManualConfig($0) } }
        .sheet(isPresented: $showHistorySheet) { HistorySheet(history: engine.state.history, pathCode: engine.state.pathCode) }
        .sheet(isPresented: $engine.showFinale) { FinaleSheet(engine: engine) }
    }

    private var palette: (dark: Bool, fg: Color, bg: Color, border: Color) {
        let d = engine.state.inPrison
        return (d, d ? Color.white : Color(hex: AppPalette.outlineHex), d ? Color.white.opacity(0.10) : Color.white.opacity(0.84), d ? Color.white.opacity(0.22) : Color(hex: 0xD0D5DD))
    }

    private var topHUD: some View {
        let p = palette
        return VStack(spacing: 6) {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    hudBtn("🎲", "Новая жизнь", p.bg, p.border) { engine.startNewAutoLife() }
                    hudBtn("⚙️", "Вручную", p.bg, p.border) { engine.isPlaying = false; showManualSheet = true }
                    hudBtn("📋", "История", p.bg, p.border) { showHistorySheet = true }
                }
                Spacer(minLength: 4)
                Text(engine.state.counterText)
                    .font(.system(.caption, design: .monospaced).weight(.semibold))
                    .foregroundStyle(p.fg)
                    .padding(.horizontal, 10).frame(minHeight: 44)
                    .background(p.bg, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(p.border, lineWidth: 1))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(engine.state.primaryStatusLine).font(.caption.weight(.semibold)).foregroundStyle(p.fg).lineLimit(1).minimumScaleFactor(0.8)
                Text(engine.state.familyStatusLine).font(.caption2).foregroundStyle(p.fg.opacity(0.82)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(p.bg, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(p.border, lineWidth: 1))
        }
    }

    private func hudBtn(_ sym: String, _ label: String, _ bg: Color, _ border: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(sym).font(.body).frame(minWidth: 44, minHeight: 44)
                .background(bg, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(border, lineWidth: 1))
        }
        .buttonStyle(.plain).accessibilityLabel(label)
    }

    private var bottomControls: some View {
        let p = palette
        let accent = Color(hex: p.dark ? AppPalette.prisonUniformHex : 0x3E5C76)
        return VStack(spacing: 6) {
            Slider(value: Binding(get: { engine.state.month }, set: { engine.seek(to: $0) }), in: AppConstants.minMonth...AppConstants.maxMonth).tint(accent)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(ChapterDot.all) { dot in
                        let hit = engine.state.month >= dot.month
                        Button { engine.seek(to: dot.month) } label: {
                            Text(dot.title).font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(hit ? Color.white : p.fg)
                                .padding(.horizontal, 7).padding(.vertical, 4).frame(minHeight: 28)
                                .background(hit ? accent : Color.clear, in: Capsule())
                                .overlay(Capsule().stroke(p.border, lineWidth: 1))
                        }.buttonStyle(.plain)
                    }
                }
            }
            HStack(spacing: 8) {
                Button { engine.togglePlayback() } label: {
                    Text(engine.isPlaying ? "Пауза" : "Плей").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Color(hex: p.dark ? AppPalette.prisonUniformHex : 0x243447), in: RoundedRectangle(cornerRadius: 12))
                }.buttonStyle(.plain).disabled(engine.activePrompt != nil)
                Button { engine.toggleSpeed() } label: {
                    Text(engine.speedMultiplier >= 2 ? "2x" : "1x").font(.system(.subheadline, design: .monospaced).weight(.semibold)).foregroundStyle(p.fg)
                        .frame(minWidth: 56, minHeight: 44)
                        .background(p.bg, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(p.border, lineWidth: 1))
                }.buttonStyle(.plain)
            }
            Text("\(AppConstants.appName) v\(AppConstants.version) · PATH: \(engine.state.pathCode)")
                .font(.system(size: 11, design: .monospaced)).foregroundStyle(p.fg.opacity(0.68))
        }
        .padding(10)
        .background(p.bg, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(p.border, lineWidth: 1))
    }
}

// MARK: - Choice Bottom Sheet

private struct ChoiceBottomSheet: View {
    @ObservedObject var engine: GameEngine
    let prompt: ChoicePrompt
    @State private var draftGender: Gender = .male
    @State private var draftName = ""
    @State private var draftCountry: Country = .easterneurope
    @State private var draftParents: ParentsType = .full
    @State private var draftSkin = 1
    @State private var draftHair = 1
    @State private var draftStyle = 0
    @State private var draftBeard = false
    @State private var draftChild = ""
    @FocusState private var textFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Capsule().fill(Color.primary.opacity(0.22)).frame(width: 36, height: 4).frame(maxWidth: .infinity)
            ScrollView { VStack(alignment: .leading, spacing: 10) { content }.padding(.bottom, 4) }.frame(maxHeight: 280)
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color(hex: 0xD0D5DD, opacity: 0.9), lineWidth: 1))
        .onAppear(perform: sync)
        .onChange(of: prompt) { _, _ in sync(); textFocused = false }
    }

    private func sync() {
        draftGender = engine.state.gender; draftName = ""; draftChild = ""
        draftCountry = engine.state.country; draftParents = engine.state.parents
        draftSkin = engine.state.skinIndex; draftHair = engine.state.hairIndex
        draftStyle = engine.state.hairStyle; draftBeard = engine.state.hasBeard
    }

    @ViewBuilder private var content: some View {
        switch prompt {
        case .start: startForm
        case .hobby:
            header("10 лет: выбор хобби", "Определит школьный реквизит")
            ForEach(Hobby.allCases) { h in row(h.title) { engine.chooseHobby(h) } }
        case .university:
            header("18 лет: образование", "Открывает доступные профессии")
            ForEach(University.allCases) { u in row(u.title, u.availableJobs.map(\.title).joined(separator: ", ")) { engine.chooseUniversity(u) } }
        case .job:
            header("22 года: профессия", engine.state.university.title)
            ForEach(engine.state.university.availableJobs) { j in row(j.title) { engine.chooseJob(j) } }
        case .marriage:
            header("27 лет: личная жизнь", "Семья или свобода")
            row("Остаться свободным") { engine.chooseMarriage(marry: false) }
            row(engine.state.gender.marryActionTitle) { engine.chooseMarriage(marry: true) }
        case .marriageCandidate:
            header("Выбор партнёра", "Имя и тип личности")
            ForEach(SpouseOption.candidates(for: engine.state.gender)) { o in row("\(o.name) · \(o.trait)", o.description, swatch: o.colorHex) { engine.chooseSpouse(o) } }
        case .childrenCount:
            header("30 лет: дети", "Выберите количество")
            row("Без детей") { engine.chooseChildrenCount(0) }
            row("1 ребёнок") { engine.chooseChildrenCount(1) }
            row("2 детей") { engine.chooseChildrenCount(2) }
        case .childNaming(let idx, let total):
            header("Имя ребёнка (\(idx + 1) из \(total))", "Выберите вариант или введите своё")
            HStack(spacing: 8) {
                ForEach(ChildNamePresets.options(forChildIndex: idx), id: \.self) { name in
                    Button { engine.submitChildName(name, index: idx, total: total) } label: {
                        Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Color.white.opacity(0.84), in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: 0xD0D5DD), lineWidth: 1))
                    }.buttonStyle(.plain)
                }
            }
            HStack(spacing: 8) {
                TextField("Своё имя ребёнка", text: $draftChild).textFieldStyle(.roundedBorder).submitLabel(.done).focused($textFocused)
                    .onSubmit { engine.submitChildName(draftChild, index: idx, total: total) }
                Button("Подтвердить") { engine.submitChildName(draftChild, index: idx, total: total) }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(.white).padding(.horizontal, 12).frame(minHeight: 44)
                    .background(Color(hex: 0x243447), in: RoundedRectangle(cornerRadius: 12))
            }
        case .jobBranch:
            if let job = engine.state.job {
                header("32 года: ветка карьеры", job.title)
                ForEach(JobBranch.allCases) { b in row(job.branchTitle(b), swatch: job.branchAccentHex(b)) { engine.chooseJobBranch(b) } }
            }
        case .moral:
            header("35 лет: моральная развилка", "Решение изменит дальнейшую жизнь")
            ForEach(CrimePath.allCases) { c in row(c.title, c.subtitle) { engine.chooseMoral(c) } }
        }
    }

    private var startForm: some View {
        VStack(alignment: .leading, spacing: 10) {
            header("\(AppConstants.appName): начало", "Пол, имя, страна и семья")
            Picker("Пол", selection: $draftGender) { ForEach(Gender.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented)
            HStack(spacing: 8) {
                ForEach(draftGender.presetNames, id: \.self) { name in
                    chip(name, draftName == name) { draftName = name }
                }
            }
            TextField("Своё имя", text: $draftName).textFieldStyle(.roundedBorder).submitLabel(.done).focused($textFocused)
            Text("Страна").font(.caption.weight(.semibold))
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                ForEach(Country.allCases) { c in chip(c.title, draftCountry == c) { draftCountry = c } }
            }
            Text("Родители").font(.caption.weight(.semibold))
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                ForEach(ParentsType.allCases) { p in chip(p.title, draftParents == p) { draftParents = p } }
            }
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Кожа").font(.caption.weight(.semibold))
                    HStack(spacing: 6) { ForEach(0..<5, id: \.self) { i in swatch(AppPalette.skinHex[i], draftSkin == i) { draftSkin = i } } }
                }
                Spacer()
                VStack(alignment: .leading, spacing: 4) {
                    Text("Волосы").font(.caption.weight(.semibold))
                    HStack(spacing: 6) { ForEach(0..<5, id: \.self) { i in swatch(AppPalette.hairHex[i], draftHair == i) { draftHair = i } } }
                }
            }
            HStack(spacing: 8) {
                Picker("Причёска", selection: $draftStyle) { ForEach(0..<4, id: \.self) { Text("Тип \($0 + 1)").tag($0) } }.pickerStyle(.segmented)
                if draftGender == .male { Toggle("Борода", isOn: $draftBeard).font(.caption.weight(.semibold)).fixedSize() }
            }
            Button {
                textFocused = false
                engine.submitStart(gender: draftGender, customName: draftName, country: draftCountry, parents: draftParents, skinIndex: draftSkin, hairIndex: draftHair, hairStyle: draftStyle, hasBeard: draftBeard)
            } label: {
                Text("Начать жизнь").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 44).background(Color(hex: 0x243447), in: RoundedRectangle(cornerRadius: 12))
            }.buttonStyle(.plain)
        }
    }

    private func header(_ title: String, _ sub: String) -> some View {
        VStack(alignment: .leading, spacing: 2) { Text(title).font(.headline); Text(sub).font(.caption).foregroundStyle(.secondary) }
    }

    private func row(_ title: String, _ sub: String? = nil, swatch: UInt32? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let swatch { RoundedRectangle(cornerRadius: 4).fill(Color(hex: swatch)).frame(width: 14, height: 14).overlay(RoundedRectangle(cornerRadius: 4).stroke(Color(hex: 0x22252A, opacity: 0.4), lineWidth: 1)) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                    if let sub { Text(sub).font(.caption2).foregroundStyle(.secondary) }
                }
                Spacer()
            }
            .padding(.horizontal, 12).padding(.vertical, 10).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(Color.white.opacity(0.84), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: 0xD0D5DD), lineWidth: 1))
        }.buttonStyle(.plain)
    }

    private func chip(_ title: String, _ sel: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.caption.weight(sel ? .semibold : .regular)).foregroundStyle(sel ? Color.white : Color.primary)
                .frame(maxWidth: .infinity, minHeight: 38).padding(.horizontal, 6)
                .background(sel ? Color(hex: 0x243447) : Color.white.opacity(0.8), in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: 0xD0D5DD), lineWidth: 1))
        }.buttonStyle(.plain)
    }

    private func swatch(_ hex: UInt32, _ sel: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Circle().fill(Color(hex: hex)).frame(width: 24, height: 24)
                .overlay(Circle().stroke(sel ? Color(hex: 0x243447) : Color(hex: 0x22252A, opacity: 0.25), lineWidth: sel ? 2.5 : 1))
        }.buttonStyle(.plain)
    }
}

// MARK: - Manual, History & Finale Sheets

private struct ManualConfigSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: GameState
    @State private var k0: String
    @State private var k1: String
    let onApply: (GameState) -> Void

    init(initialState: GameState, onApply: @escaping (GameState) -> Void) {
        _draft = State(initialValue: initialState)
        _k0 = State(initialValue: initialState.childrenNames.indices.contains(0) ? initialState.childrenNames[0] : ChildNamePresets.options(forChildIndex: 0)[0])
        _k1 = State(initialValue: initialState.childrenNames.indices.contains(1) ? initialState.childrenNames[1] : ChildNamePresets.options(forChildIndex: 1)[0])
        self.onApply = onApply
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Персонаж") {
                    Picker("Пол", selection: $draft.gender) { ForEach(Gender.allCases) { Text($0.title).tag($0) } }
                    TextField("Имя героя", text: $draft.playerName).submitLabel(.done)
                    Picker("Кожа", selection: $draft.skinIndex) { ForEach(0..<5, id: \.self) { Text(AppPalette.skinNames[$0]).tag($0) } }
                    Picker("Волосы", selection: $draft.hairIndex) { ForEach(0..<5, id: \.self) { Text(AppPalette.hairNames[$0]).tag($0) } }
                    Picker("Причёска", selection: $draft.hairStyle) { ForEach(0..<4, id: \.self) { Text("Тип \($0 + 1)").tag($0) } }
                    if draft.gender == .male { Toggle("Борода", isOn: $draft.hasBeard) }
                    Toggle("Очки", isOn: $draft.wearsGlasses)
                }
                Section("Страна и семья") {
                    Picker("Страна", selection: $draft.country) { ForEach(Country.allCases) { Text($0.title).tag($0) } }
                    Picker("Родители", selection: $draft.parents) { ForEach(ParentsType.allCases) { Text($0.title).tag($0) } }
                    Picker("Хобби", selection: $draft.hobby) { ForEach(Hobby.allCases) { Text($0.title).tag($0) } }
                }
                Section("Образование и карьера") {
                    Picker("Образование", selection: $draft.university) { ForEach(University.allCases) { Text($0.title).tag($0) } }
                        .onChange(of: draft.university) { _, u in if let j = draft.job, !u.availableJobs.contains(j) { draft.job = u.availableJobs.first } }
                    Picker("Профессия", selection: Binding(get: { draft.job ?? draft.university.availableJobs[0] }, set: { draft.job = $0 })) {
                        ForEach(draft.university.availableJobs) { Text($0.title).tag($0) }
                    }
                    let job = draft.job ?? draft.university.availableJobs[0]
                    Picker("Ветка", selection: Binding(get: { draft.jobBranch ?? .branchA }, set: { draft.jobBranch = $0 })) {
                        Text(job.branchTitle(.branchA)).tag(JobBranch.branchA); Text(job.branchTitle(.branchB)).tag(JobBranch.branchB)
                    }
                }
                Section("Личная жизнь") {
                    Toggle("В браке", isOn: $draft.married)
                    if draft.married {
                        Picker("Партнёр", selection: Binding(get: {
                            let list = SpouseOption.candidates(for: draft.gender)
                            return list.contains { $0.id == draft.spouseId } ? (draft.spouseId ?? list[0].id) : list[0].id
                        }, set: { draft.spouseId = $0 })) {
                            ForEach(SpouseOption.candidates(for: draft.gender)) { Text("\($0.name) (\($0.trait))").tag($0.id) }
                        }
                    }
                    Stepper("Дети: \(draft.childrenCount)", value: $draft.childrenCount, in: 0...2)
                    if draft.childrenCount >= 1 { TextField("Имя 1-го ребёнка", text: $k0).submitLabel(.done) }
                    if draft.childrenCount >= 2 { TextField("Имя 2-го ребёнка", text: $k1).submitLabel(.done) }
                }
                Section("Моральный путь и возраст") {
                    Picker("Путь", selection: $draft.crimePath) { ForEach(CrimePath.allCases) { Text($0.title).tag($0) } }
                    Text("Месяц: \(Int(draft.month)) (\(draft.counterText))").font(.caption)
                    Slider(value: $draft.month, in: AppConstants.minMonth...AppConstants.maxMonth)
                }
            }
            .navigationTitle("Вручную").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Применить") { draft.childrenNames = [k0, k1]; onApply(draft); dismiss() } }
            }
        }
    }
}

private struct HistorySheet: View {
    @Environment(\.dismiss) private var dismiss
    let history: [DecisionRecord], pathCode: String
    var body: some View {
        NavigationStack {
            List {
                if history.isEmpty { Text("Решения ещё не приняты.").foregroundStyle(.secondary) }
                ForEach(history) { item in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(item.stageTitle).font(.subheadline.weight(.semibold))
                            Spacer()
                            Text(item.ageBadge).font(.system(.caption2, design: .monospaced)).foregroundStyle(.secondary)
                        }
                        Text(item.value).font(.caption).foregroundStyle(.secondary)
                    }.padding(.vertical, 2)
                }
            }
            .navigationTitle("История · \(pathCode)").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Закрыть") { dismiss() } } }
        }
    }
}

private struct FinaleSheet: View {
    @ObservedObject var engine: GameEngine
    var body: some View {
        NavigationStack {
            List {
                Section("Итог жизни") {
                    LabeledContent("Имя", value: engine.state.playerName)
                    LabeledContent("Страна", value: engine.state.country.title)
                    LabeledContent("Родители", value: engine.state.parents.title)
                    LabeledContent("Образование", value: engine.state.university.title)
                    LabeledContent("Карьера", value: engine.state.jobDisplayText)
                    LabeledContent("Путь", value: engine.state.crimePath.title)
                    LabeledContent("Код пути", value: engine.state.pathCode)
                }
                Section("Семья") {
                    LabeledContent("Брак", value: (engine.state.married && engine.state.spouseName != nil && engine.state.spouseTrait != nil) ? "\(engine.state.spouseName!) (\(engine.state.spouseTrait!))" : engine.state.gender.singleLabel)
                    LabeledContent("Дети", value: engine.state.childrenNames.isEmpty ? "Нет" : engine.state.childrenNames.joined(separator: ", "))
                }
                Section("История решений") {
                    ForEach(engine.state.history) { item in
                        HStack(alignment: .top) {
                            Text(item.ageBadge).font(.system(.caption2, design: .monospaced)).foregroundStyle(.secondary).frame(width: 82, alignment: .leading)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.stageTitle).font(.caption.weight(.semibold))
                                Text(item.value).font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("\(AppConstants.appName) — Финал").navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                Button { engine.startFreshManualLife() } label: {
                    Text("Начать новую жизнь").font(.headline).foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(Color(hex: 0x243447), in: RoundedRectangle(cornerRadius: 14))
                }.buttonStyle(.plain).padding().background(.ultraThinMaterial)
            }
        }
    }
}
