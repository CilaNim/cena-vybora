// The Cost — Native Flat-Vector SwiftUI Canvas Renderer (v1.3.0)

import SwiftUI

struct SceneRenderer: View {
    let stage: LifeStage
    let age: Int
    let heightCm: Double
    let bmi: Double
    let health: Int
    let mind: Int

    private static let virtualWidth: CGFloat = 400
    private static let virtualHeight: CGFloat = 150
    private static let groundY: CGFloat = 128

    var body: some View {
        Canvas { context, size in
            let scaleX = size.width / Self.virtualWidth
            let scaleY = size.height / Self.virtualHeight
            let skyColor = skyColorForStage()
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(skyColor))

            var scene = context
            scene.scaleBy(x: scaleX, y: scaleY)

            drawHorizonProps(&scene)
            drawGround(&scene)
            drawHero(&scene, x: 76, groundY: Self.groundY)
            drawAccentProps(&scene)
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(AppPalette.steelDark, lineWidth: 1.5)
        )
    }

    private func skyColorForStage() -> Color {
        switch stage {
        case .infant: return Color(hex: 0x3E2731)
        case .child, .teen: return Color(hex: 0x3A4466)
        case .young: return Color(hex: 0x262B44)
        case .adult: return age >= 45 ? Color(hex: 0x181425) : Color(hex: 0x262B44)
        case .elder: return Color(hex: 0x733E39)
        }
    }

    private func drawHorizonProps(_ ctx: inout GraphicsContext) {
        // Distant sun/moon circle
        let celestialColor: Color = (stage == .elder || stage == .infant) ? AppPalette.amber : (stage == .adult && age >= 45 ? AppPalette.softWhite.opacity(0.85) : AppPalette.softYellow.opacity(0.9))
        let cx: CGFloat = stage == .elder ? 320 : 335
        let cy: CGFloat = stage == .elder ? 76 : 36
        ctx.fill(Path(ellipseIn: CGRect(x: cx - 14, y: cy - 14, width: 28, height: 28)), with: .color(celestialColor))

        switch stage {
        case .infant:
            // Warm nursery window & crib silhouette
            let win = CGRect(x: 240, y: 20, width: 64, height: 54)
            ctx.fill(Path(win), with: .color(AppPalette.softYellow.opacity(0.28)))
            ctx.stroke(Path(win), with: .color(AppPalette.skinLight.opacity(0.65)), lineWidth: 2)
            ctx.stroke(Path { p in
                p.move(to: CGPoint(x: 272, y: 20)); p.addLine(to: CGPoint(x: 272, y: 74))
                p.move(to: CGPoint(x: 240, y: 47)); p.addLine(to: CGPoint(x: 304, y: 47))
            }, with: .color(AppPalette.skinLight.opacity(0.55)), lineWidth: 1.5)
            let crib = CGRect(x: 138, y: 92, width: 56, height: 36)
            ctx.stroke(Path(roundedRect: crib, cornerRadius: 3), with: .color(AppPalette.ochre), lineWidth: 2)
            for i in 1...4 {
                let bx = 138 + CGFloat(i) * 11
                ctx.stroke(Path { p in p.move(to: CGPoint(x: bx, y: 92)); p.addLine(to: CGPoint(x: bx, y: 128)) }, with: .color(AppPalette.ochre), lineWidth: 1.5)
            }
        case .child, .teen:
            // Schoolyard panel buildings & trees
            let b1 = CGRect(x: 150, y: 44, width: 58, height: 84)
            let b2 = CGRect(x: 220, y: 58, width: 70, height: 70)
            ctx.fill(Path(b1), with: .color(AppPalette.slate))
            ctx.fill(Path(b2), with: .color(AppPalette.brick.opacity(0.75)))
            drawWindows(&ctx, in: b1, rows: 4, cols: 3)
            drawWindows(&ctx, in: b2, rows: 3, cols: 4)
            drawTree(&ctx, x: 326, groundY: Self.groundY, scale: 0.9)
            drawTree(&ctx, x: 124, groundY: Self.groundY, scale: 0.72)
        case .young:
            // City skyline & street lamp
            let blocks: [(CGFloat, CGFloat, CGFloat)] = [(130, 56, 36), (174, 34, 42), (226, 62, 48), (284, 42, 40), (336, 52, 48)]
            for (bx, by, bw) in blocks {
                let rect = CGRect(x: bx, y: by, width: bw, height: Self.groundY - by)
                ctx.fill(Path(rect), with: .color(AppPalette.steelDark))
                drawWindows(&ctx, in: rect, rows: 4, cols: 2)
            }
        case .adult:
            // Evening apartment blocks or crisis night bridge
            let blocks: [(CGFloat, CGFloat, CGFloat)] = [(140, 48, 52), (206, 36, 58), (278, 54, 48), (338, 66, 44)]
            for (bx, by, bw) in blocks {
                let rect = CGRect(x: bx, y: by, width: bw, height: Self.groundY - by)
                ctx.fill(Path(rect), with: .color(age >= 45 ? AppPalette.slate : AppPalette.steelDark))
                drawWindows(&ctx, in: rect, rows: 4, cols: 3)
            }
            if age >= 45 {
                // Rain streaks
                for i in 0..<18 {
                    let rx = CGFloat((i * 23 + 11) % 390)
                    let ry = CGFloat((i * 19 + 7) % 105)
                    ctx.stroke(Path { p in
                        p.move(to: CGPoint(x: rx, y: ry))
                        p.addLine(to: CGPoint(x: rx - 4, y: ry + 11))
                    }, with: .color(AppPalette.cyan.opacity(0.28)), lineWidth: 1)
                }
            }
        case .elder:
            // Sunset park alley trees & bench
            drawTree(&ctx, x: 150, groundY: Self.groundY, scale: 1.05)
            drawTree(&ctx, x: 256, groundY: Self.groundY, scale: 0.95)
            drawTree(&ctx, x: 356, groundY: Self.groundY, scale: 1.1)
            ctx.fill(Path(CGRect(x: 192, y: 112, width: 40, height: 6)), with: .color(AppPalette.ochre))
            ctx.fill(Path(CGRect(x: 196, y: 118, width: 4, height: 10)), with: .color(AppPalette.darkBrown))
            ctx.fill(Path(CGRect(x: 224, y: 118, width: 4, height: 10)), with: .color(AppPalette.darkBrown))
        }
    }

    private func drawWindows(_ ctx: inout GraphicsContext, in rect: CGRect, rows: Int, cols: Int) {
        let cellW = rect.width / CGFloat(cols + 1)
        let cellH = (rect.height - 14) / CGFloat(rows + 1)
        for r in 0..<rows {
            for c in 0..<cols {
                let lit = ((r + c) % 2 == 0) || stage == .adult
                let wx = rect.minX + cellW * CGFloat(c + 1) - 3
                let wy = rect.minY + 10 + cellH * CGFloat(r)
                ctx.fill(Path(CGRect(x: wx, y: wy, width: 6, height: 6)), with: .color(lit ? AppPalette.softYellow.opacity(0.65) : AppPalette.night.opacity(0.5)))
            }
        }
    }

    private func drawTree(_ ctx: inout GraphicsContext, x: CGFloat, groundY: CGFloat, scale: CGFloat) {
        let trunkH = 26 * scale
        ctx.fill(Path(CGRect(x: x - 3 * scale, y: groundY - trunkH, width: 6 * scale, height: trunkH)), with: .color(AppPalette.darkBrown))
        ctx.fill(Path(ellipseIn: CGRect(x: x - 18 * scale, y: groundY - trunkH - 22 * scale, width: 36 * scale, height: 28 * scale)), with: .color(AppPalette.darkGreen))
    }

    private func drawGround(_ ctx: inout GraphicsContext) {
        ctx.fill(Path(CGRect(x: 0, y: Self.groundY, width: Self.virtualWidth, height: Self.virtualHeight - Self.groundY)), with: .color(AppPalette.night.opacity(0.88)))
        ctx.stroke(Path { p in
            p.move(to: CGPoint(x: 0, y: Self.groundY))
            p.addLine(to: CGPoint(x: Self.virtualWidth, y: Self.groundY))
        }, with: .color(AppPalette.coldGrey), lineWidth: 2)
    }

    private func drawAccentProps(_ ctx: inout GraphicsContext) {
        // Warm street lamp next to hero path
        ctx.stroke(Path { p in
            p.move(to: CGPoint(x: 28, y: Self.groundY))
            p.addLine(to: CGPoint(x: 28, y: 52))
            p.addLine(to: CGPoint(x: 42, y: 52))
        }, with: .color(AppPalette.steelLight), lineWidth: 2)
        ctx.fill(Path(ellipseIn: CGRect(x: 37, y: 52, width: 10, height: 6)), with: .color(AppPalette.softYellow))
    }

    private func drawHero(_ ctx: inout GraphicsContext, x: CGFloat, groundY: CGFloat) {
        // Scale silhouette directly from actual heightCm (50..186) & BMI (body width)
        let hNorm = min(max((heightCm - 50.0) / 136.0, 0.0), 1.0)
        let totalH = CGFloat(36.0 + hNorm * 58.0)
        let bmiWidthBoost = age >= 12 ? CGFloat(min(max((bmi - 20.0) / 12.0, -0.15), 0.7)) : 0.0
        let torsoW = CGFloat(14.0 + hNorm * 8.0) * (1.0 + bmiWidthBoost)
        let headR = stage == .infant ? CGFloat(9.5) : CGFloat(7.5 + hNorm * 3.0)
        let legH = stage == .infant ? CGFloat(7.0) : totalH * 0.36
        let torsoH = max(14.0, totalH - legH - headR * 1.9)

        let coatColor: Color
        switch stage {
        case .infant: coatColor = AppPalette.softWhite
        case .child: coatColor = AppPalette.green
        case .teen: coatColor = AppPalette.cyan.opacity(0.85)
        case .young: coatColor = AppPalette.brick
        case .adult: coatColor = age >= 45 ? AppPalette.coldGrey : AppPalette.ochre
        case .elder: coatColor = AppPalette.brick
        }
        let hairColor: Color = stage == .elder ? AppPalette.softWhite : (age >= 45 ? AppPalette.steelLight : AppPalette.darkBrown)

        var hero = ctx
        if stage == .elder {
            hero.translateBy(x: x, y: groundY)
            hero.rotate(by: .degrees(5.5))
            hero.translateBy(x: -x, y: -groundY)
        }

        // Shadow
        hero.fill(Path(ellipseIn: CGRect(x: x - torsoW * 0.75, y: groundY - 3, width: torsoW * 1.5, height: 6)), with: .color(AppPalette.night.opacity(0.55)))

        // Legs
        let legW: CGFloat = max(4.5, torsoW * 0.28)
        let hipY = groundY - legH
        hero.fill(Path(roundedRect: CGRect(x: x - torsoW * 0.32 - legW / 2, y: hipY, width: legW, height: legH), cornerRadius: 2), with: .color(AppPalette.steelDark))
        hero.fill(Path(roundedRect: CGRect(x: x + torsoW * 0.32 - legW / 2, y: hipY, width: legW, height: legH), cornerRadius: 2), with: .color(AppPalette.steelDark))

        // Torso
        let torsoTop = hipY - torsoH
        hero.fill(Path(roundedRect: CGRect(x: x - torsoW / 2, y: torsoTop, width: torsoW, height: torsoH + 3), cornerRadius: 4), with: .color(coatColor))
        hero.stroke(Path(roundedRect: CGRect(x: x - torsoW / 2, y: torsoTop, width: torsoW, height: torsoH + 3), cornerRadius: 4), with: .color(AppPalette.night), lineWidth: 1.5)

        // Head
        let headCY = torsoTop - headR * 0.9
        hero.fill(Path(ellipseIn: CGRect(x: x - headR, y: headCY - headR, width: headR * 2, height: headR * 2)), with: .color(AppPalette.skinLight))
        hero.stroke(Path(ellipseIn: CGRect(x: x - headR, y: headCY - headR, width: headR * 2, height: headR * 2)), with: .color(AppPalette.night), lineWidth: 1.5)

        // Hair cap
        hero.fill(Path { p in
            p.addArc(center: CGPoint(x: x, y: headCY - 1), radius: headR + 0.5, startAngle: .degrees(185), endAngle: .degrees(355), clockwise: false)
            p.closeSubpath()
        }, with: .color(hairColor))

        // Eyes & mood line
        let eyeY = headCY - 0.5
        hero.fill(Path(ellipseIn: CGRect(x: x - 4, y: eyeY, width: 2.2, height: 2.2)), with: .color(AppPalette.night))
        hero.fill(Path(ellipseIn: CGRect(x: x + 2, y: eyeY, width: 2.2, height: 2.2)), with: .color(AppPalette.night))
        let mouthY = headCY + headR * 0.42
        let sad = health < 35 || mind < 35
        hero.stroke(Path { p in
            p.move(to: CGPoint(x: x - 3.5, y: mouthY + (sad ? 1.5 : 0)))
            p.addQuadCurve(to: CGPoint(x: x + 3.5, y: mouthY + (sad ? 1.5 : 0)), control: CGPoint(x: x, y: mouthY + (sad ? -2.0 : 2.5)))
        }, with: .color(AppPalette.night), lineWidth: 1.2)
    }
}
