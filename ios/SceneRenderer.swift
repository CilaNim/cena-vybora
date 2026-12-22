// The Cost — Native Flat-Vector SwiftUI Canvas Renderer (v1.2.0)

import SwiftUI

struct SceneRenderer: View {
    @ObservedObject var engine: GameEngine

    private static let virtualWidth: CGFloat = 400
    private static let virtualHeight: CGFloat = 460
    private static let groundY: CGFloat = 390
    private static let heroX: CGFloat = 200
    private static let companionX: CGFloat = 120
    private static let child1X: CGFloat = 275
    private static let child2X: CGFloat = 325
    private static let stroke = StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
    private static let thin = StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)

    var body: some View {
        Canvas { context, size in
            let s = engine.state
            let scale = min(size.width / Self.virtualWidth, size.height / Self.virtualHeight)
            let ox = (size.width - Self.virtualWidth * scale) / 2
            let oy = (size.height - Self.virtualHeight * scale) / 2

            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(engine.visualBgRGB.color))
            let sgY = oy + Self.groundY * scale
            context.fill(Path(CGRect(x: 0, y: sgY, width: size.width, height: max(0, size.height - sgY))), with: .color(Color(hex: AppPalette.groundHex, opacity: s.inPrison ? 0.45 : 0.14)))
            strokeLine(&context, from: CGPoint(x: 0, y: sgY), to: CGPoint(x: size.width, y: sgY), color: Color(hex: AppPalette.outlineHex, opacity: s.inPrison ? 0.55 : 0.35), style: Self.stroke)

            var scene = context
            scene.translateBy(x: ox, y: oy)
            scene.scaleBy(x: scale, y: scale)

            drawBackground(&scene, state: s)
            if s.month <= 0 {
                drawWomb(&scene, month: s.month, pulse: engine.wombPulseTime, skin: s.currentSkinRGB.color)
            } else {
                if engine.companionAlpha > 0.02 { var c = scene; c.opacity = engine.companionAlpha; drawCompanion(&c, state: s) }
                if engine.childrenAlpha > 0.02 { var c = scene; c.opacity = engine.childrenAlpha; drawChildren(&c, state: s) }
                drawHero(&scene, state: s)
            }
            if engine.prisonAlpha > 0.02 { var c = scene; c.opacity = engine.prisonAlpha; drawPrisonBars(&c) }
        }
        .accessibilityLabel(Text("Сцена жизни: \(engine.state.primaryStatusLine)"))
    }

    // MARK: - Flat Vector Primitives

    private func fillRect(_ c: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color, r: CGFloat = 0, stroke: Color? = nil) {
        let path = r > 0 ? Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r) : Path(CGRect(x: x, y: y, width: w, height: h))
        c.fill(path, with: .color(color))
        if let stroke { c.stroke(path, with: .color(stroke), style: r >= 3 ? Self.stroke : Self.thin) }
    }

    private func fillOval(_ c: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color, stroke: Color? = nil) {
        let path = Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h))
        c.fill(path, with: .color(color))
        if let stroke { c.stroke(path, with: .color(stroke), style: Self.thin) }
    }

    private func strokeLine(_ c: inout GraphicsContext, from a: CGPoint, to b: CGPoint, color: Color, style: StrokeStyle = Self.thin) {
        var p = Path(); p.move(to: a); p.addLine(to: b); c.stroke(p, with: .color(color), style: style)
    }

    private func poly(_ p: inout Path, _ pts: [(CGFloat, CGFloat)]) {
        guard let f = pts.first else { return }
        p.move(to: CGPoint(x: f.0, y: f.1))
        for pt in pts.dropFirst() { p.addLine(to: CGPoint(x: pt.0, y: pt.1)) }
        p.closeSubpath()
    }

    // MARK: - Layer 1: Background (6 countries at opacity 0.25)

    private func drawBackground(_ c: inout GraphicsContext, state: GameState) {
        let g = Self.groundY
        if state.month >= 720 && !state.inPrison {
            fillOval(&c, 265, 84, 92, 92, Color(hex: AppPalette.sunDiskHex, opacity: 0.45))
        }

        var p = Path()
        switch state.country {
        case .easterneurope:
            for (x, h, w) in [(24, 115, 62), (98, 145, 70), (235, 102, 58), (312, 128, 64)] { p.addRect(CGRect(x: x, y: Int(g) - h, width: w, height: h)) }
            poly(&p, [(196, g), (196, g - 118), (204, g - 165), (212, g - 118), (212, g)])
            p.addRect(CGRect(x: 16, y: g - 52, width: 4, height: 52)); p.addEllipse(in: CGRect(x: 7, y: g - 84, width: 22, height: 38))
            p.addRect(CGRect(x: 300, y: g - 48, width: 4, height: 48)); p.addEllipse(in: CGRect(x: 291, y: g - 76, width: 22, height: 34))
        case .usa:
            for (x, h, w) in [(20, 155, 42), (68, 195, 50), (126, 125, 44), (256, 165, 48), (312, 205, 52)] { p.addRect(CGRect(x: x, y: Int(g) - h, width: w, height: h)) }
            p.addRect(CGRect(x: 138, y: g - 160, width: 20, height: 18)); poly(&p, [(136, g - 160), (148, g - 172), (160, g - 160)])
            p.addRect(CGRect(x: 140, y: g - 142, width: 3, height: 17)); p.addRect(CGRect(x: 153, y: g - 142, width: 3, height: 17))
        case .japan:
            poly(&p, [(110, g), (215, g - 168), (245, g - 168), (350, g)])
            p.addRect(CGRect(x: 42, y: g - 68, width: 8, height: 68)); p.addRect(CGRect(x: 84, y: g - 68, width: 8, height: 68))
            p.addRect(CGRect(x: 30, y: g - 76, width: 74, height: 8)); p.addRect(CGRect(x: 36, y: g - 58, width: 62, height: 5))
            for (x, y, w, h) in [(312, 28, 44, 28), (304, 35, 60, 7), (318, 58, 32, 23), (310, 65, 48, 7), (324, 86, 20, 21), (318, 92, 32, 6)] { p.addRect(CGRect(x: x, y: Int(g) - y, width: w, height: h)) }
        case .germany:
            p.addRect(CGRect(x: 28, y: g - 64, width: 56, height: 64)); poly(&p, [(22, g - 64), (56, g - 108), (90, g - 64)])
            p.addRect(CGRect(x: 112, y: g - 148, width: 36, height: 148)); poly(&p, [(110, g - 148), (130, g - 182), (150, g - 148)])
            p.addRect(CGRect(x: 332, y: g - 125, width: 5, height: 125))
            poly(&p, [(334, g - 125), (304, g - 165), (310, g - 169)]); poly(&p, [(334, g - 125), (374, g - 115), (372, g - 109)]); poly(&p, [(334, g - 125), (326, g - 78), (332, g - 78)])
        case .brazil:
            p.move(to: CGPoint(x: 0, y: g))
            p.addQuadCurve(to: CGPoint(x: 160, y: g - 10), control: CGPoint(x: 75, y: g - 145))
            p.addQuadCurve(to: CGPoint(x: 310, y: g - 8), control: CGPoint(x: 245, y: g - 125))
            p.addQuadCurve(to: CGPoint(x: 400, y: g), control: CGPoint(x: 365, y: g - 75))
            p.closeSubpath()
            for px in [CGFloat(56), CGFloat(340)] {
                p.addRect(CGRect(x: px, y: g - 92, width: 6, height: 92))
                p.addEllipse(in: CGRect(x: px - 22, y: g - 104, width: 32, height: 10)); p.addEllipse(in: CGRect(x: px - 4, y: g - 104, width: 32, height: 10))
            }
        case .egypt:
            poly(&p, [(20, g), (105, g - 132), (190, g)]); poly(&p, [(155, g), (230, g - 104), (305, g)]); poly(&p, [(270, g), (316, g - 68), (362, g)])
            p.addRect(CGRect(x: 374, y: g - 64, width: 5, height: 64)); p.addEllipse(in: CGRect(x: 356, y: g - 74, width: 40, height: 10))
        }
        c.fill(p, with: .color(Color(hex: state.inPrison ? 0x181C20 : 0x22252A, opacity: 0.25)))

        if state.month >= Double(AppConstants.retirementMonth) && !state.inPrison {
            let wood = Color(hex: AppPalette.retirementWoodHex), leg = Color(hex: AppPalette.outlineHex)
            fillRect(&c, 290, g - 38, 78, 11, wood); fillRect(&c, 286, g - 21, 86, 6, wood)
            fillRect(&c, 296, g - 38, 5, 38, leg); fillRect(&c, 357, g - 38, 5, 38, leg)
        }
    }

    // MARK: - Womb (-9..0)

    private func drawWomb(_ c: inout GraphicsContext, month: Double, pulse: Double, skin: Color) {
        let s = CGFloat((0.25 + max(0, min(1, (month + 9) / 9)) * 0.70) * (1.0 + sin(pulse * 3.0) * 0.03))
        let outer = Path(ellipseIn: CGRect(x: 114, y: 118, width: 172, height: 204))
        c.fill(outer, with: .color(Color(hex: 0xD8C9BC, opacity: 0.55)))
        c.stroke(outer, with: .color(Color(hex: 0xA89382, opacity: 0.75)), style: Self.stroke)
        var ctx = c; ctx.translateBy(x: 200, y: 220); ctx.scaleBy(x: s, y: s)
        let outline = Color(hex: AppPalette.outlineHex)
        var body = Path()
        body.move(to: CGPoint(x: -10, y: -12))
        body.addCurve(to: CGPoint(x: -2, y: 40), control1: CGPoint(x: -36, y: 8), control2: CGPoint(x: -26, y: 38))
        body.addCurve(to: CGPoint(x: 18, y: 26), control1: CGPoint(x: 12, y: 42), control2: CGPoint(x: 24, y: 36))
        body.addCurve(to: CGPoint(x: 12, y: -12), control1: CGPoint(x: 12, y: 12), control2: CGPoint(x: 20, y: -4))
        body.closeSubpath()
        ctx.fill(body, with: .color(skin)); ctx.stroke(body, with: .color(outline), style: Self.stroke)
        let head = Path(ellipseIn: CGRect(x: -22, y: -56, width: 46, height: 48))
        ctx.fill(head, with: .color(skin)); ctx.stroke(head, with: .color(outline), style: Self.stroke)
        var eye = Path(); eye.move(to: CGPoint(x: 6, y: -32)); eye.addQuadCurve(to: CGPoint(x: 15, y: -32), control: CGPoint(x: 10, y: -28))
        ctx.stroke(eye, with: .color(outline), style: Self.thin)
    }

    // MARK: - Layers 2 & 3: Companion & Children

    private func drawCompanion(_ c: inout GraphicsContext, state: GameState) {
        let outline = Color(hex: AppPalette.outlineHex)
        if state.month <= 144 {
            let skin = state.currentSkinRGB.color, hair = Color(hex: AppPalette.hairHex[state.hairIndex % 5])
            let (s1, s2, accent): (Color, Color, Color?) = switch state.parents {
            case .full: (Color(hex: 0x5B7B8C), Color(hex: 0x9C6B73), nil)
            case .single: (Color(hex: 0x5B7B8C), .clear, nil)
            case .strict: (Color(hex: AppPalette.strictParentHex), Color(hex: AppPalette.strictParentHex), nil)
            case .creative: (Color(hex: 0x5A636E), Color(hex: 0x6F7A6B), Color(hex: AppPalette.creativeAccentHex))
            }
            drawSimpleFigure(&c, x: Self.companionX, y: Self.groundY, h: 150, shirt: s1, skin: skin, hair: hair, scarf: accent, outline: outline)
            if state.parents != .single {
                drawSimpleFigure(&c, x: Self.companionX - 46, y: Self.groundY, h: 158, shirt: s2, skin: skin, hair: hair, scarf: accent, outline: outline)
            }
        } else if state.married && state.month >= 324 {
            let base = RGBColor(hex: state.gender == .male ? 0x4A3525 : 0x1F1D1A)
            let hair = state.grayLevel >= 1.0 ? Color(hex: AppPalette.grayFullHex) : RGBColor.lerp(base, RGBColor(hex: AppPalette.grayPartialHex), t: state.grayLevel).color
            drawSimpleFigure(&c, x: Self.companionX, y: Self.groundY, h: state.gender == .male ? 148 : 158, shirt: Color(hex: state.spouseColorHex), skin: Color(hex: AppPalette.skinHex[1]), hair: hair, scarf: nil, outline: outline)
        }
    }

    private func drawChildren(_ c: inout GraphicsContext, state: GameState) {
        let outline = Color(hex: AppPalette.outlineHex)
        let kidScale = CGFloat(min(0.55, 0.30 + max(0, min(1, (state.month - 360) / 216)) * 0.25))
        let hair = Color(hex: AppPalette.hairHex[state.hairIndex % 5])
        let xs = state.childrenCount == 1 ? [Self.child1X] : [Self.child1X, Self.child2X]
        for (i, x) in xs.enumerated() {
            drawSimpleFigure(&c, x: x, y: Self.groundY, h: 152 * kidScale, shirt: Color(hex: i == 0 ? 0x5E859E : 0xA87654), skin: state.currentSkinRGB.color, hair: hair, scarf: nil, outline: outline)
        }
    }

    private func drawSimpleFigure(_ c: inout GraphicsContext, x: CGFloat, y: CGFloat, h: CGFloat, shirt: Color, skin: Color, hair: Color, scarf: Color?, outline: Color) {
        let hr = max(7, h * 0.105), torsoH = h * 0.36, legH = h * 0.42, sw = max(16, h * 0.21)
        let hipY = y - legH, topY = hipY - torsoH, hcy = topY - hr * 1.05
        fillRect(&c, x - sw * 0.38, hipY, sw * 0.30, legH, Color(hex: AppPalette.casualPantsHex))
        fillRect(&c, x + sw * 0.08, hipY, sw * 0.30, legH, Color(hex: AppPalette.casualPantsHex))
        fillRect(&c, x - sw / 2, topY, sw, torsoH, shirt, r: max(4, sw * 0.2), stroke: outline)
        if let scarf { fillRect(&c, x - sw * 0.38, topY - 2, sw * 0.76, max(5, h * 0.045), scarf, r: 2) }
        fillOval(&c, x - hr, hcy - hr, hr * 2, hr * 2, skin, stroke: outline)
        var cap = Path(); cap.addArc(center: CGPoint(x: x, y: hcy - hr * 0.12), radius: hr * 1.03, startAngle: .degrees(185), endAngle: .degrees(355), clockwise: false); cap.closeSubpath()
        c.fill(cap, with: .color(hair))
        let er = max(1.1, hr * 0.11)
        fillOval(&c, x - hr * 0.36 - er, hcy - er, er * 2, er * 2, outline)
        fillOval(&c, x + hr * 0.36 - er, hcy - er, er * 2, er * 2, outline)
        var sm = Path(); sm.move(to: CGPoint(x: x - hr * 0.24, y: hcy + hr * 0.38))
        sm.addQuadCurve(to: CGPoint(x: x + hr * 0.24, y: hcy + hr * 0.38), control: CGPoint(x: x, y: hcy + hr * 0.56))
        c.stroke(sm, with: .color(outline), style: Self.thin)
    }

    // MARK: - Layers 4-8: Hero (upright legs, tilted torso from hip at age 59+)

    private func heroGeo(_ s: GameState) -> (h: CGFloat, hr: CGFloat, sw: CGFloat) {
        let m = s.month, male = s.gender == .male
        if m <= 60 { return (CGFloat(70 + max(0, (m - 1) / 59) * 35), 1 / 3.5, male ? 24 : 22) }
        if m <= 192 { return (CGFloat(110 + (m - 61) / 131 * 45), 1 / 5.5, male ? 30 : 27) }
        if m <= 696 { return (CGFloat(s.gender.adultHeight), 1 / 7.0, male ? 38 : 31) }
        return (CGFloat(s.gender.elderHeight), 1 / 7.0, male ? 36 : 30)
    }

    private func drawHero(_ c: inout GraphicsContext, state s: GameState) {
        let g = heroGeo(s)
        let outline = Color(hex: AppPalette.outlineHex), skin = s.currentSkinRGB.color
        let hair = s.currentHairRGB.color, outfit = Color(hex: s.activeOutfitHex)
        let headH = g.h * g.hr, headW = headH * 0.88
        let legH = max(20, (g.h - headH) * 0.50), torsoH = max(18, g.h - headH - legH)
        let stride: CGFloat = engine.isPlaying ? CGFloat(sin(engine.walkPhase)) * 4.0 : 0.0
        let legW = max(7, g.sw * 0.30)

        var base = c
        base.translateBy(x: Self.heroX, y: Self.groundY)
        fillOval(&base, -g.sw * 0.65, -4, g.sw * 1.3, 8, Color(hex: AppPalette.outlineHex, opacity: 0.16))

        if s.hobby == .street && s.month >= 120 && s.month < 216 && !s.inPrison {
            fillRect(&base, -28, -7, 56, 5, Color(hex: 0x3A424D), r: 2.5)
            fillOval(&base, -18, -3, 6, 6, Color(hex: 0xD96B27)); fillOval(&base, 12, -3, 6, 6, Color(hex: 0xD96B27))
        }

        // Upright legs & shoes anchored to ground y = 390
        let pants = Color(hex: s.inPrison ? AppPalette.prisonUniformHex : AppPalette.casualPantsHex)
        let lx = -g.sw * 0.36 + stride * 0.5, rx = g.sw * 0.06 - stride * 0.5
        fillRect(&base, lx, -legH, legW, legH, pants, r: 3, stroke: outline)
        fillRect(&base, rx, -legH, legW, legH, pants, r: 3, stroke: outline)
        fillRect(&base, lx - 2, -5, legW + 4, 5, outline, r: 2)
        fillRect(&base, rx - 2, -5, legW + 4, 5, outline, r: 2)

        // Translate to hip and apply elder 6° forward lean to upper body only
        var upper = base
        upper.translateBy(x: 0, y: -legH)
        if engine.elderTiltDeg > 0.05 { upper.rotate(by: .degrees(engine.elderTiltDeg)) }

        let torsoTop = -torsoH
        fillRect(&upper, -g.sw / 2, torsoTop, g.sw, torsoH, outfit, r: 6, stroke: outline)
        drawUniformDetails(&upper, state: s, top: torsoTop, th: torsoH, sw: g.sw)

        let armW = max(6, g.sw * 0.22), armH = torsoH * 0.85
        let lh = CGPoint(x: -g.sw / 2 - armW * 0.35, y: torsoTop + armH)
        let rh = CGPoint(x: g.sw / 2 + armW * 0.35, y: torsoTop + armH - stride * 0.3)
        fillRect(&upper, -g.sw / 2 - armW * 0.8, torsoTop + 4, armW, armH, outfit, r: 3, stroke: outline)
        fillRect(&upper, g.sw / 2 - armW * 0.2, torsoTop + 4, armW, armH - stride * 0.3, outfit, r: 3, stroke: outline)
        fillOval(&upper, lh.x - 4.5, lh.y - 4.5, 9, 9, skin, stroke: outline)
        fillOval(&upper, rh.x - 4.5, rh.y - 4.5, 9, 9, skin, stroke: outline)
        if s.married && s.month >= 324 && !s.inPrison { fillOval(&upper, lh.x - 2.2, lh.y - 2.2, 4.4, 4.4, Color(hex: AppPalette.ringGoldHex)) }

        // Head, hair, headgear, face, wrinkles, beard, glasses
        let hcy = torsoTop - headH * 0.54
        let hRect = CGRect(x: -headW / 2, y: hcy - headH / 2, width: headW, height: headH)
        fillOval(&upper, hRect.minX, hRect.minY, hRect.width, hRect.height, skin, stroke: outline)
        drawHairAndHeadgear(&upper, state: s, hr: hRect, hair: hair, outline: outline)

        let eyeY = hcy - headH * 0.06, ex = headW * 0.22, er = max(1.6, headW * 0.07)
        fillOval(&upper, -ex - er, eyeY - er, er * 2, er * 2, outline)
        fillOval(&upper, ex - er, eyeY - er, er * 2, er * 2, outline)
        strokeLine(&upper, from: CGPoint(x: -ex - 3.5, y: eyeY - er * 2.5), to: CGPoint(x: -ex + 3, y: eyeY - er * 2.8), color: hair)
        strokeLine(&upper, from: CGPoint(x: ex - 3, y: eyeY - er * 2.8), to: CGPoint(x: ex + 3.5, y: eyeY - er * 2.5), color: hair)

        if s.month >= Double(AppConstants.autoAgingMonth) {
            let wc = Color(hex: AppPalette.outlineHex, opacity: 0.4)
            let ws = StrokeStyle(lineWidth: 1, lineCap: .round)
            strokeLine(&upper, from: CGPoint(x: -headW * 0.24, y: eyeY - headH * 0.2), to: CGPoint(x: headW * 0.24, y: eyeY - headH * 0.2), color: wc, style: ws)
            strokeLine(&upper, from: CGPoint(x: -ex - 5, y: eyeY + 1), to: CGPoint(x: -ex - 2, y: eyeY + 3), color: wc, style: ws)
            strokeLine(&upper, from: CGPoint(x: ex + 5, y: eyeY + 1), to: CGPoint(x: ex + 2, y: eyeY + 3), color: wc, style: ws)
        }
        if s.gender == .male && s.hasBeard && s.month >= 216 {
            var beard = Path(); beard.addArc(center: CGPoint(x: 0, y: hcy + headH * 0.08), radius: headW * 0.44, startAngle: .degrees(18), endAngle: .degrees(162), clockwise: false); beard.closeSubpath()
            upper.fill(beard, with: .color(hair))
        }
        var mouth = Path(); mouth.move(to: CGPoint(x: -headW * 0.16, y: hcy + headH * 0.23))
        if s.inPrison { mouth.addLine(to: CGPoint(x: headW * 0.16, y: hcy + headH * 0.23)) }
        else { mouth.addQuadCurve(to: CGPoint(x: headW * 0.16, y: hcy + headH * 0.23), control: CGPoint(x: 0, y: hcy + headH * 0.34)) }
        upper.stroke(mouth, with: .color(outline), style: Self.thin)

        if s.effectiveGlasses {
            let gw = ex * 0.92, gh = max(6, er * 3.4), fc = Color(hex: AppPalette.glassesFrameHex)
            let lLens = CGRect(x: -ex - gw / 2, y: eyeY - gh / 2, width: gw, height: gh)
            let rLens = CGRect(x: ex - gw / 2, y: eyeY - gh / 2, width: gw, height: gh)
            upper.stroke(Path(roundedRect: lLens, cornerRadius: 2), with: .color(fc), style: Self.thin)
            upper.stroke(Path(roundedRect: rLens, cornerRadius: 2), with: .color(fc), style: Self.thin)
            strokeLine(&upper, from: CGPoint(x: lLens.maxX, y: eyeY), to: CGPoint(x: rLens.minX, y: eyeY), color: fc)
        }

        drawHandProp(&upper, state: s, rh: rh, legH: legH, outline: outline)
    }

    private func drawUniformDetails(_ c: inout GraphicsContext, state s: GameState, top: CGFloat, th: CGFloat, sw: CGFloat) {
        guard !s.inPrison, !s.inTheftRecovery, s.month >= 264, let job = s.job else { return }
        let br = s.month >= 384 ? s.jobBranch : nil
        switch job {
        case .doctor:
            var st = Path(); st.move(to: CGPoint(x: -8, y: top + 2)); st.addQuadCurve(to: CGPoint(x: 8, y: top + 2), control: CGPoint(x: 0, y: top + 24))
            c.stroke(st, with: .color(Color(hex: 0x22252A)), style: Self.stroke)
            fillOval(&c, -3, top + 19, 6, 6, Color(hex: 0x8A95A5))
        case .chef:
            fillRect(&c, -sw * 0.36, top + th * 0.35, sw * 0.72, th * 0.65, Color(hex: br == .branchB ? 0x8A4F2B : 0x2C2C2C))
        case .entrepreneur:
            var tie = Path(); poly(&tie, [(-2.5, top + 2), (2.5, top + 2), (4, top + th * 0.55), (0, top + th * 0.68), (-4, top + th * 0.55)])
            c.fill(tie, with: .color(Color(hex: br == .branchA ? 0x9E2A2B : 0x5C636A)))
        case .police:
            fillOval(&c, 4, top + 10, 6, 6, Color(hex: 0xF2C12E))
        default: break
        }
    }

    private func drawHairAndHeadgear(_ c: inout GraphicsContext, state s: GameState, hr: CGRect, hair: Color, outline: Color) {
        let cx = hr.midX, ty = hr.minY, w = hr.width, h = hr.height
        switch s.hairStyle % 4 {
        case 0:
            var p = Path(); p.addArc(center: CGPoint(x: cx, y: hr.midY - h * 0.14), radius: w * 0.52, startAngle: .degrees(185), endAngle: .degrees(355), clockwise: false); p.closeSubpath()
            c.fill(p, with: .color(hair))
        case 1:
            var p = Path(); p.move(to: CGPoint(x: hr.minX - 1, y: hr.midY - h * 0.10))
            p.addQuadCurve(to: CGPoint(x: hr.maxX + 1, y: hr.midY - h * 0.14), control: CGPoint(x: cx - w * 0.12, y: ty - h * 0.28))
            p.addLine(to: CGPoint(x: cx + w * 0.18, y: hr.midY - h * 0.26)); p.closeSubpath()
            c.fill(p, with: .color(hair))
        case 2: // Side locks leaving eyes, mouth & wrinkles uncovered
            fillRect(&c, hr.minX - 4, ty + h * 0.12, 7, h * 0.92, hair, r: 3)
            fillRect(&c, hr.maxX - 3, ty + h * 0.12, 7, h * 0.92, hair, r: 3)
            var top = Path(); top.addArc(center: CGPoint(x: cx, y: hr.midY - h * 0.12), radius: w * 0.54, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false); top.closeSubpath()
            c.fill(top, with: .color(hair))
        default:
            fillOval(&c, cx - w * 0.52, ty - 4, w * 0.56, h * 0.42, hair)
            fillOval(&c, cx - w * 0.08, ty - 6, w * 0.58, h * 0.44, hair)
            fillOval(&c, cx - w * 0.30, ty - 9, w * 0.60, h * 0.38, hair)
        }

        if s.hobby == .street && s.month >= 120 && s.month < 216 && !s.inPrison {
            fillRect(&c, hr.minX - 1, ty - 3, w + 2, h * 0.30, Color(hex: 0x3A424D), r: 4)
            fillRect(&c, cx, ty + h * 0.18, w * 0.72, 4, Color(hex: 0x22252A))
        }
        guard !s.inPrison, !s.inTheftRecovery, s.month >= 264, let job = s.job else { return }
        let br = s.month >= 384 ? s.jobBranch : nil
        if job == .builder {
            let hc = Color(hex: br == .branchB ? 0xF7F9FA : 0xF2C12E)
            var dome = Path(); dome.addArc(center: CGPoint(x: cx, y: ty + h * 0.18), radius: w * 0.56, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false); dome.closeSubpath()
            c.fill(dome, with: .color(hc)); c.stroke(dome, with: .color(outline), style: Self.thin)
            fillRect(&c, hr.minX - 4, ty + h * 0.15, w + 8, 4, hc)
        } else if job == .chef && br == .branchA {
            fillRect(&c, cx - w * 0.44, ty - h * 0.58, w * 0.88, h * 0.72, Color(hex: 0xFFFFFF), r: 6, stroke: outline)
        } else if job == .musician && br == .branchA {
            var band = Path(); band.addArc(center: CGPoint(x: cx, y: hr.midY - h * 0.05), radius: w * 0.56, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            c.stroke(band, with: .color(Color(hex: 0x22252A)), style: Self.stroke)
            fillRect(&c, hr.minX - 4, hr.midY - 6, 6, 12, Color(hex: 0x22252A), r: 2)
            fillRect(&c, hr.maxX - 2, hr.midY - 6, 6, 12, Color(hex: 0x22252A), r: 2)
        } else if job == .police && br == .branchB {
            fillRect(&c, hr.minX - 2, ty - 4, w + 4, h * 0.28, Color(hex: 0x243447))
            fillRect(&c, hr.minX - 3, ty + h * 0.20, w + 6, 4, Color(hex: 0x11151A))
            fillOval(&c, cx - 2, ty + 1, 4, 4, Color(hex: 0xF2C12E))
        } else if job == .driver && br == .branchA {
            fillRect(&c, hr.minX - 1, ty - 3, w + 2, h * 0.28, Color(hex: 0x2D3748), r: 3)
            fillRect(&c, cx, ty + h * 0.19, w * 0.72, 4, Color(hex: 0x1F2933))
        }
    }

    private func drawHandProp(_ c: inout GraphicsContext, state s: GameState, rh: CGPoint, legH: CGFloat, outline: Color) {
        if s.inPrison { return }
        let hx = rh.x, hy = rh.y
        if s.month >= Double(AppConstants.retirementMonth) {
            if s.hobby == .reading {
                fillRect(&c, hx - 2, hy - 8, 15, 18, Color(hex: 0x4A6FA5), r: 2, stroke: outline)
            } else {
                strokeLine(&c, from: CGPoint(x: hx + 2, y: hy), to: CGPoint(x: hx + 10, y: legH), color: Color(hex: AppPalette.retirementWoodHex), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
            return
        }
        if s.month >= 120 && s.month < 264 {
            switch s.hobby {
            case .sport: fillOval(&c, hx - 2, hy - 2, 16, 16, Color(hex: 0xD96B27), stroke: outline)
            case .art: fillRect(&c, hx - 1, hy - 6, 14, 18, Color(hex: 0x8A5A3B), stroke: outline)
            case .coding: fillRect(&c, hx - 2, hy - 6, 18, 13, Color(hex: 0x2B303A), r: 2)
            case .reading: fillRect(&c, hx - 2, hy - 6, 16, 14, Color(hex: 0x4A6FA5), r: 1.5)
            case .street: break
            }
            return
        }
        guard !s.inTheftRecovery, s.month >= 264, let job = s.job else { return }
        let br = s.month >= 384 ? s.jobBranch : nil
        if (job == .programmer && br == .branchA) || (job == .architect && br == .branchB) || (job == .driver && br == .branchB) || job == .entrepreneur {
            if job == .entrepreneur && br == .branchB { fillRect(&c, hx - 1, hy - 6, 15, 19, Color(hex: 0x4E4A46), r: 2, stroke: outline) }
            else {
                strokeLine(&c, from: CGPoint(x: hx - 2, y: hy + 3), to: CGPoint(x: hx - 2, y: hy - 1), color: outline)
                strokeLine(&c, from: CGPoint(x: hx - 2, y: hy - 1), to: CGPoint(x: hx + 6, y: hy - 1), color: outline)
                strokeLine(&c, from: CGPoint(x: hx + 6, y: hy - 1), to: CGPoint(x: hx + 6, y: hy + 3), color: outline)
                fillRect(&c, hx - 9, hy + 3, 22, 16, Color(hex: 0x11151A), r: 2)
            }
            return
        }
        switch job {
        case .programmer: fillRect(&c, hx - 2, hy - 6, 18, 12, Color(hex: 0x8A95A5), r: 2, stroke: outline)
        case .architect:
            if br == .branchA { fillRect(&c, hx - 2, hy - 6, 15, 18, Color(hex: 0x2B303A), r: 2) }
            else { fillRect(&c, hx + 1, hy - 22, 8, 34, Color(hex: 0xD9D2C5), r: 3, stroke: outline) }
        case .chef:
            strokeLine(&c, from: CGPoint(x: hx, y: hy), to: CGPoint(x: hx + 14, y: hy - 14), color: Color(hex: 0x8A95A5), style: Self.stroke)
            fillOval(&c, hx + 10, hy - 19, 8, 8, Color(hex: 0x8A95A5))
        case .teacher:
            for i in 0..<(br == .branchB ? 3 : 1) { fillRect(&c, hx - 2, hy - CGFloat(i) * 6 - 4, 16, 6, Color(hex: 0x3C5E8A), stroke: outline) }
        case .builder:
            if br == .branchA { fillRect(&c, hx - 1, hy - 6, 15, 19, Color(hex: 0x4A6FA5), r: 2, stroke: outline) }
        case .musician:
            if br == .branchB { fillRect(&c, hx - 1, hy - 6, 14, 17, Color(hex: 0xF7F9FA), stroke: outline) }
            else { fillOval(&c, hx - 2, hy - 4, 15, 19, Color(hex: 0xB57A45), stroke: outline); fillRect(&c, hx + 4, hy - 28, 3.5, 26, Color(hex: 0x4A3525)) }
        case .police:
            fillRect(&c, hx - 1, hy - 8, 9, 16, Color(hex: 0x1F2933), r: 2)
            strokeLine(&c, from: CGPoint(x: hx + 5, y: hy - 8), to: CGPoint(x: hx + 5, y: hy - 18), color: outline)
        case .driver:
            c.stroke(Path(ellipseIn: CGRect(x: hx, y: hy, width: 8, height: 8)), with: .color(Color(hex: 0xF2C12E)), style: Self.thin)
            fillRect(&c, hx + 3, hy + 8, 2.5, 8, Color(hex: 0xF2C12E))
        default: break
        }
    }

    // MARK: - Layer 9: Prison Bars

    private func drawPrisonBars(_ c: inout GraphicsContext) {
        let bar = Color(hex: AppPalette.prisonBarsHex)
        for x in [CGFloat(30), 82, 134, 266, 318, 370] { fillRect(&c, x, 0, 10, Self.virtualHeight, bar) }
        fillRect(&c, 0, 58, Self.virtualWidth, 10, bar); fillRect(&c, 0, 342, Self.virtualWidth, 10, bar)
    }
}
