// The Cost — Native Flat-Vector & Pixel-Block SwiftUI Canvas Renderer (v1.4.0)

import SwiftUI

// MARK: - Flat-Vector Stage Scene Banner (400x150 Virtual Canvas)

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
            guard size.width > 0, size.height > 0 else { return }

            let scaleX = size.width / Self.virtualWidth
            let scaleY = size.height / Self.virtualHeight
            let skyColor = skyColorForStage()
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(skyColor))

            var scene = context
            scene.scaleBy(x: scaleX, y: scaleY)

            drawSkyBands(&scene)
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
        case .infant:
            return AppPalette.darkBrown
        case .child, .teen:
            return AppPalette.steelDark
        case .young:
            return AppPalette.slate
        case .adult:
            return age >= 45 ? AppPalette.night : AppPalette.slate
        case .elder:
            return AppPalette.brick
        }
    }

    private func drawSkyBands(_ ctx: inout GraphicsContext) {
        switch stage {
        case .infant:
            // Subtle warm nursery wallpaper vertical stripes & baseboard trim
            for x in stride(from: CGFloat(12), to: Self.virtualWidth, by: 28) {
                ctx.fill(
                    Path(CGRect(x: x, y: 0, width: 6, height: Self.groundY)),
                    with: .color(AppPalette.brick.opacity(0.35))
                )
            }
            ctx.fill(
                Path(CGRect(x: 0, y: Self.groundY - 6, width: Self.virtualWidth, height: 6)),
                with: .color(AppPalette.ochre.opacity(0.55))
            )
        case .child:
            // Dawn horizon band & flat clouds
            ctx.fill(
                Path(CGRect(x: 0, y: 88, width: Self.virtualWidth, height: Self.groundY - 88)),
                with: .color(AppPalette.ochre.opacity(0.22))
            )
            drawCloud(&ctx, x: 66, y: 24, width: 42)
            drawCloud(&ctx, x: 214, y: 30, width: 48)
        case .teen:
            // Cool daytime horizon & flat clouds
            ctx.fill(
                Path(CGRect(x: 0, y: 92, width: Self.virtualWidth, height: Self.groundY - 92)),
                with: .color(AppPalette.coldGrey.opacity(0.28))
            )
            drawCloud(&ctx, x: 96, y: 22, width: 52)
            drawCloud(&ctx, x: 244, y: 34, width: 44)
        case .young:
            // Dusk city horizon glow
            ctx.fill(
                Path(CGRect(x: 0, y: 96, width: Self.virtualWidth, height: Self.groundY - 96)),
                with: .color(AppPalette.steelDark.opacity(0.55))
            )
        case .adult:
            if age >= 45 {
                // Crisis night overcast band
                ctx.fill(
                    Path(CGRect(x: 0, y: 86, width: Self.virtualWidth, height: Self.groundY - 86)),
                    with: .color(AppPalette.slate.opacity(0.65))
                )
            } else {
                // Warm evening horizon & quiet stars
                ctx.fill(
                    Path(CGRect(x: 0, y: 94, width: Self.virtualWidth, height: Self.groundY - 94)),
                    with: .color(AppPalette.brick.opacity(0.32))
                )
                let stars: [(CGFloat, CGFloat)] = [(42, 18), (112, 28), (186, 16), (262, 24), (376, 20)]
                for (sx, sy) in stars {
                    ctx.fill(
                        Path(CGRect(x: sx, y: sy, width: 2, height: 2)),
                        with: .color(AppPalette.softWhite.opacity(0.75))
                    )
                }
            }
        case .elder:
            // Layered sunset sky strips
            ctx.fill(
                Path(CGRect(x: 0, y: 58, width: Self.virtualWidth, height: 34)),
                with: .color(AppPalette.ochre.opacity(0.65))
            )
            ctx.fill(
                Path(CGRect(x: 0, y: 92, width: Self.virtualWidth, height: Self.groundY - 92)),
                with: .color(AppPalette.amber.opacity(0.42))
            )
        }
    }

    private func drawCloud(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, width: CGFloat) {
        ctx.fill(
            Path(roundedRect: CGRect(x: x, y: y, width: width, height: 7), cornerRadius: 2),
            with: .color(AppPalette.softWhite.opacity(0.28))
        )
        ctx.fill(
            Path(roundedRect: CGRect(x: x + 8, y: y - 4, width: width - 16, height: 5), cornerRadius: 2),
            with: .color(AppPalette.softWhite.opacity(0.28))
        )
    }

    private func drawHorizonProps(_ ctx: inout GraphicsContext) {
        // Distant sun/moon circle (skip outdoor sun inside infant nursery)
        if stage != .infant {
            let celestialColor: Color
            if stage == .elder {
                celestialColor = AppPalette.amber
            } else if stage == .adult && age >= 45 {
                celestialColor = AppPalette.softWhite.opacity(0.85)
            } else {
                celestialColor = AppPalette.softYellow.opacity(0.9)
            }
            let cx: CGFloat = stage == .elder ? 320 : 335
            let cy: CGFloat = stage == .elder ? 84 : 34
            let outerR: CGFloat = stage == .elder ? 20 : 14
            ctx.fill(
                Path(ellipseIn: CGRect(x: cx - outerR, y: cy - outerR, width: outerR * 2, height: outerR * 2)),
                with: .color(celestialColor)
            )
            if stage == .elder {
                ctx.fill(
                    Path(ellipseIn: CGRect(x: cx - 13, y: cy - 13, width: 26, height: 26)),
                    with: .color(AppPalette.softYellow)
                )
            }
        }

        switch stage {
        case .infant:
            // Sunlit nursery window with curtains, shelf & crib silhouette
            let win = CGRect(x: 244, y: 18, width: 66, height: 54)
            ctx.fill(Path(win), with: .color(AppPalette.softYellow.opacity(0.32)))
            ctx.fill(Path(CGRect(x: 244, y: 18, width: 66, height: 20)), with: .color(AppPalette.cyan.opacity(0.25)))
            ctx.stroke(Path(win), with: .color(AppPalette.skinLight.opacity(0.75)), lineWidth: 2)
            ctx.stroke(Path { p in
                p.move(to: CGPoint(x: 277, y: 18))
                p.addLine(to: CGPoint(x: 277, y: 72))
                p.move(to: CGPoint(x: 244, y: 45))
                p.addLine(to: CGPoint(x: 310, y: 45))
            }, with: .color(AppPalette.skinLight.opacity(0.65)), lineWidth: 1.5)
            // Curtains
            ctx.fill(Path(CGRect(x: 236, y: 16, width: 10, height: 60)), with: .color(AppPalette.softWhite.opacity(0.8)))
            ctx.fill(Path(CGRect(x: 308, y: 16, width: 10, height: 60)), with: .color(AppPalette.softWhite.opacity(0.8)))
            // Wall shelf with colored blocks
            ctx.fill(Path(CGRect(x: 332, y: 54, width: 46, height: 4)), with: .color(AppPalette.ochre))
            ctx.fill(Path(CGRect(x: 338, y: 44, width: 8, height: 10)), with: .color(AppPalette.cyan))
            ctx.fill(Path(CGRect(x: 348, y: 46, width: 8, height: 8)), with: .color(AppPalette.red))
            ctx.fill(Path(CGRect(x: 358, y: 43, width: 8, height: 11)), with: .color(AppPalette.green))
            // Wooden crib
            let crib = CGRect(x: 138, y: 90, width: 62, height: 38)
            ctx.fill(Path(CGRect(x: 140, y: 112, width: 58, height: 10)), with: .color(AppPalette.softWhite.opacity(0.85)))
            ctx.fill(Path(CGRect(x: 140, y: 118, width: 58, height: 4)), with: .color(AppPalette.cyan.opacity(0.75)))
            ctx.stroke(Path(roundedRect: crib, cornerRadius: 3), with: .color(AppPalette.ochre), lineWidth: 2)
            for i in 1...4 {
                let bx = 138 + CGFloat(i) * 12
                ctx.stroke(Path { p in
                    p.move(to: CGPoint(x: bx, y: 90))
                    p.addLine(to: CGPoint(x: bx, y: 128))
                }, with: .color(AppPalette.ochre), lineWidth: 1.5)
            }

        case .child, .teen:
            // Schoolyard panel buildings, brick school & courtyard trees
            let b1 = CGRect(x: 148, y: 44, width: 58, height: Self.groundY - 44)
            let b2 = CGRect(x: 218, y: 58, width: 74, height: Self.groundY - 58)
            ctx.fill(Path(b1), with: .color(AppPalette.slate))
            ctx.fill(Path(b2), with: .color(AppPalette.brick.opacity(0.85)))
            ctx.fill(Path(CGRect(x: 216, y: 56, width: 78, height: 3)), with: .color(AppPalette.ochre))
            drawWindows(&ctx, in: b1, rows: 4, cols: 3)
            drawWindows(&ctx, in: b2, rows: 3, cols: 4)
            // Low courtyard fence
            ctx.stroke(Path { p in
                p.move(to: CGPoint(x: 0, y: Self.groundY - 10))
                p.addLine(to: CGPoint(x: Self.virtualWidth, y: Self.groundY - 10))
            }, with: .color(AppPalette.slate.opacity(0.7)), lineWidth: 1.5)
            drawTree(&ctx, x: 328, groundY: Self.groundY, scale: 0.92)
            drawTree(&ctx, x: 124, groundY: Self.groundY, scale: 0.74)

        case .young:
            // City skyline & utility wire
            let blocks: [(CGFloat, CGFloat, CGFloat)] = [
                (126, 56, 36), (170, 32, 42), (222, 60, 48), (280, 40, 42), (332, 50, 52),
            ]
            for (index, block) in blocks.enumerated() {
                let rect = CGRect(x: block.0, y: block.1, width: block.2, height: Self.groundY - block.1)
                ctx.fill(Path(rect), with: .color(index % 2 == 0 ? AppPalette.steelDark : AppPalette.coldGrey.opacity(0.55)))
                drawWindows(&ctx, in: rect, rows: 4, cols: 2)
            }

        case .adult:
            // Evening apartment blocks or crisis night bridge & rain
            let blocks: [(CGFloat, CGFloat, CGFloat)] = [
                (138, 48, 52), (204, 36, 58), (276, 54, 48), (336, 66, 46),
            ]
            for (bx, by, bw) in blocks {
                let rect = CGRect(x: bx, y: by, width: bw, height: Self.groundY - by)
                ctx.fill(Path(rect), with: .color(age >= 45 ? AppPalette.slate : AppPalette.steelDark))
                drawWindows(&ctx, in: rect, rows: 4, cols: 3)
            }
            if age >= 45 {
                // Elevated bridge beam & neon sign accent
                ctx.fill(Path(CGRect(x: 112, y: 94, width: 288, height: 5)), with: .color(AppPalette.steelDark))
                ctx.fill(Path(CGRect(x: 224, y: 66, width: 22, height: 4)), with: .color(AppPalette.red.opacity(0.85)))
                ctx.fill(Path(CGRect(x: 292, y: 74, width: 18, height: 4)), with: .color(AppPalette.cyan.opacity(0.75)))
                // Rain streaks
                for i in 0..<20 {
                    let rx = CGFloat((i * 23 + 11) % 390)
                    let ry = CGFloat((i * 19 + 7) % 108)
                    ctx.stroke(Path { p in
                        p.move(to: CGPoint(x: rx, y: ry))
                        p.addLine(to: CGPoint(x: rx - 4, y: ry + 11))
                    }, with: .color(AppPalette.cyan.opacity(0.28)), lineWidth: 1)
                }
            }

        case .elder:
            // Distant silhouette hill, sunset park alley trees & wooden bench
            ctx.fill(
                Path(ellipseIn: CGRect(x: 90, y: 106, width: 180, height: 44)),
                with: .color(AppPalette.darkBrown.opacity(0.65))
            )
            ctx.fill(
                Path(ellipseIn: CGRect(x: 240, y: 108, width: 190, height: 44)),
                with: .color(AppPalette.darkBrown.opacity(0.65))
            )
            drawTree(&ctx, x: 150, groundY: Self.groundY, scale: 1.05)
            drawTree(&ctx, x: 256, groundY: Self.groundY, scale: 0.95)
            drawTree(&ctx, x: 356, groundY: Self.groundY, scale: 1.1)
            // Park bench
            ctx.fill(Path(CGRect(x: 190, y: 108, width: 42, height: 4)), with: .color(AppPalette.ochre))
            ctx.fill(Path(CGRect(x: 188, y: 114, width: 46, height: 5)), with: .color(AppPalette.skinLight))
            ctx.fill(Path(CGRect(x: 194, y: 119, width: 4, height: 9)), with: .color(AppPalette.darkBrown))
            ctx.fill(Path(CGRect(x: 224, y: 119, width: 4, height: 9)), with: .color(AppPalette.darkBrown))
        }
    }

    private func drawWindows(_ ctx: inout GraphicsContext, in rect: CGRect, rows: Int, cols: Int) {
        let cellW = rect.width / CGFloat(cols + 1)
        let cellH = (rect.height - 14) / CGFloat(rows + 1)
        for r in 0..<rows {
            for c in 0..<cols {
                let lit = ((r + c) % 2 == 0) || (stage == .adult && age < 45)
                let wx = rect.minX + cellW * CGFloat(c + 1) - 3
                let wy = rect.minY + 10 + cellH * CGFloat(r)
                let winColor: Color
                if lit {
                    winColor = (stage == .adult && age >= 45) ? AppPalette.cyan.opacity(0.45) : AppPalette.softYellow.opacity(0.65)
                } else {
                    winColor = AppPalette.night.opacity(0.5)
                }
                ctx.fill(Path(CGRect(x: wx, y: wy, width: 6, height: 6)), with: .color(winColor))
            }
        }
    }

    private func drawTree(_ ctx: inout GraphicsContext, x: CGFloat, groundY: CGFloat, scale: CGFloat) {
        let trunkH = 26 * scale
        ctx.fill(
            Path(CGRect(x: x - 3 * scale, y: groundY - trunkH, width: 6 * scale, height: trunkH)),
            with: .color(AppPalette.darkBrown)
        )
        ctx.fill(
            Path(ellipseIn: CGRect(x: x - 18 * scale, y: groundY - trunkH - 22 * scale, width: 36 * scale, height: 28 * scale)),
            with: .color(AppPalette.darkGreen)
        )
        ctx.fill(
            Path(ellipseIn: CGRect(x: x - 11 * scale, y: groundY - trunkH - 20 * scale, width: 16 * scale, height: 12 * scale)),
            with: .color(AppPalette.green.opacity(0.42))
        )
    }

    private func drawGround(_ ctx: inout GraphicsContext) {
        let groundRect = CGRect(x: 0, y: Self.groundY, width: Self.virtualWidth, height: Self.virtualHeight - Self.groundY)
        if stage == .infant {
            ctx.fill(Path(groundRect), with: .color(AppPalette.ochre.opacity(0.85)))
            ctx.stroke(Path { p in
                p.move(to: CGPoint(x: 0, y: Self.groundY))
                p.addLine(to: CGPoint(x: Self.virtualWidth, y: Self.groundY))
            }, with: .color(AppPalette.skinLight), lineWidth: 2)
            // Cozy nursery rug under hero
            ctx.fill(
                Path(roundedRect: CGRect(x: 34, y: Self.groundY + 5, width: 96, height: 12), cornerRadius: 3),
                with: .color(AppPalette.slate)
            )
            ctx.fill(
                Path(roundedRect: CGRect(x: 42, y: Self.groundY + 8, width: 80, height: 6), cornerRadius: 2),
                with: .color(AppPalette.amber.opacity(0.8))
            )
        } else {
            ctx.fill(Path(groundRect), with: .color(AppPalette.night.opacity(0.9)))
            let curbColor: Color = stage == .elder ? AppPalette.ochre : AppPalette.coldGrey
            ctx.stroke(Path { p in
                p.move(to: CGPoint(x: 0, y: Self.groundY))
                p.addLine(to: CGPoint(x: Self.virtualWidth, y: Self.groundY))
            }, with: .color(curbColor), lineWidth: 2)
        }
    }

    private func drawAccentProps(_ ctx: inout GraphicsContext) {
        if stage == .infant {
            // Stacked nursery toy blocks beside hero
            ctx.fill(Path(CGRect(x: 24, y: Self.groundY - 12, width: 12, height: 12)), with: .color(AppPalette.amber))
            ctx.stroke(Path(CGRect(x: 24, y: Self.groundY - 12, width: 12, height: 12)), with: .color(AppPalette.night), lineWidth: 1.2)
            ctx.fill(Path(CGRect(x: 37, y: Self.groundY - 10, width: 10, height: 10)), with: .color(AppPalette.cyan))
            ctx.stroke(Path(CGRect(x: 37, y: Self.groundY - 10, width: 10, height: 10)), with: .color(AppPalette.night), lineWidth: 1.2)
            ctx.fill(Path(CGRect(x: 29, y: Self.groundY - 21, width: 9, height: 9)), with: .color(AppPalette.red))
            ctx.stroke(Path(CGRect(x: 29, y: Self.groundY - 21, width: 9, height: 9)), with: .color(AppPalette.night), lineWidth: 1.2)
            return
        }

        // Warm street lamp next to hero path
        ctx.stroke(Path { p in
            p.move(to: CGPoint(x: 28, y: Self.groundY))
            p.addLine(to: CGPoint(x: 28, y: 52))
            p.addLine(to: CGPoint(x: 42, y: 52))
        }, with: .color(AppPalette.steelLight), lineWidth: 2)
        let bulbColor: Color = (stage == .adult && age >= 45) ? AppPalette.cyan : AppPalette.softYellow
        ctx.fill(Path(ellipseIn: CGRect(x: 37, y: 52, width: 10, height: 6)), with: .color(bulbColor))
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
        case .teen: coatColor = AppPalette.cyan.opacity(0.9)
        case .young: coatColor = AppPalette.brick
        case .adult: coatColor = age >= 45 ? AppPalette.coldGrey : AppPalette.ochre
        case .elder: coatColor = AppPalette.brick
        }
        let hairColor: Color = stage == .elder
            ? AppPalette.softWhite
            : (age >= 45 ? AppPalette.steelLight : AppPalette.darkBrown)

        var hero = ctx
        if stage == .elder {
            hero.translateBy(x: x, y: groundY)
            hero.rotate(by: .degrees(5.5))
            hero.translateBy(x: -x, y: -groundY)
        }

        // Ground shadow
        hero.fill(
            Path(ellipseIn: CGRect(x: x - torsoW * 0.75, y: groundY - 3, width: torsoW * 1.5, height: 6)),
            with: .color(AppPalette.night.opacity(0.55))
        )

        // Small backpack behind child
        let hipY = groundY - legH
        let torsoTop = hipY - torsoH
        if stage == .child {
            let pack = CGRect(x: x - torsoW / 2 - 5, y: torsoTop + 3, width: 6, height: max(10, torsoH * 0.6))
            hero.fill(Path(roundedRect: pack, cornerRadius: 2), with: .color(AppPalette.brick))
            hero.stroke(Path(roundedRect: pack, cornerRadius: 2), with: .color(AppPalette.night), lineWidth: 1.2)
        }

        // Legs
        let legW: CGFloat = max(4.5, torsoW * 0.28)
        hero.fill(
            Path(roundedRect: CGRect(x: x - torsoW * 0.32 - legW / 2, y: hipY, width: legW, height: legH), cornerRadius: 2),
            with: .color(AppPalette.steelDark)
        )
        hero.fill(
            Path(roundedRect: CGRect(x: x + torsoW * 0.32 - legW / 2, y: hipY, width: legW, height: legH), cornerRadius: 2),
            with: .color(AppPalette.steelDark)
        )

        // Torso
        let torsoRect = CGRect(x: x - torsoW / 2, y: torsoTop, width: torsoW, height: torsoH + 3)
        hero.fill(Path(roundedRect: torsoRect, cornerRadius: 4), with: .color(coatColor))
        if stage == .infant {
            hero.fill(
                Path(CGRect(x: x - torsoW / 2 + 1.5, y: torsoTop + torsoH * 0.45, width: torsoW - 3, height: 3)),
                with: .color(AppPalette.amber)
            )
        } else if stage == .adult || stage == .elder {
            hero.fill(
                Path(CGRect(x: x - 2, y: torsoTop + 2, width: 4, height: torsoH - 2)),
                with: .color(stage == .elder ? AppPalette.darkBrown : AppPalette.brick)
            )
        }
        hero.stroke(Path(roundedRect: torsoRect, cornerRadius: 4), with: .color(AppPalette.night), lineWidth: 1.5)

        // Elder walking cane
        if stage == .elder {
            let caneX = x + torsoW * 0.65 + 4
            hero.stroke(Path { p in
                p.move(to: CGPoint(x: caneX - 3, y: hipY - 2))
                p.addLine(to: CGPoint(x: caneX, y: hipY - 2))
                p.addLine(to: CGPoint(x: caneX + 1, y: groundY))
            }, with: .color(AppPalette.ochre), lineWidth: 2)
        }

        // Head
        let headCY = torsoTop - headR * 0.9
        let headRect = CGRect(x: x - headR, y: headCY - headR, width: headR * 2, height: headR * 2)
        hero.fill(Path(ellipseIn: headRect), with: .color(AppPalette.skinLight))
        hero.stroke(Path(ellipseIn: headRect), with: .color(AppPalette.night), lineWidth: 1.5)

        // Hair cap
        hero.fill(Path { p in
            p.addArc(
                center: CGPoint(x: x, y: headCY - 1),
                radius: headR + 0.5,
                startAngle: .degrees(185),
                endAngle: .degrees(355),
                clockwise: false
            )
            p.closeSubpath()
        }, with: .color(hairColor))

        // Eyes, elder glasses & mood line
        let eyeY = headCY - 0.5
        hero.fill(Path(ellipseIn: CGRect(x: x - 4, y: eyeY, width: 2.2, height: 2.2)), with: .color(AppPalette.night))
        hero.fill(Path(ellipseIn: CGRect(x: x + 2, y: eyeY, width: 2.2, height: 2.2)), with: .color(AppPalette.night))
        if stage == .elder {
            hero.stroke(Path(CGRect(x: x - 5.5, y: eyeY - 1.2, width: 4.8, height: 4.2)), with: .color(AppPalette.night), lineWidth: 1)
            hero.stroke(Path(CGRect(x: x + 0.8, y: eyeY - 1.2, width: 4.8, height: 4.2)), with: .color(AppPalette.night), lineWidth: 1)
        }

        let mouthY = headCY + headR * 0.42
        let sad = health < 35 || mind < 35
        hero.stroke(Path { p in
            p.move(to: CGPoint(x: x - 3.5, y: mouthY + (sad ? 1.5 : 0)))
            p.addQuadCurve(
                to: CGPoint(x: x + 3.5, y: mouthY + (sad ? 1.5 : 0)),
                control: CGPoint(x: x, y: mouthY + (sad ? -2.0 : 2.5))
            )
        }, with: .color(AppPalette.night), lineWidth: 1.2)
    }
}

// MARK: - Aging & BMI Pixel-Block Avatar Portrait (32x32 Virtual Grid)

struct AvatarPortraitView: View {
    let age: Int
    let bmi: Double
    let generation: Int
    let health: Int
    let onTap: () -> Void

    var body: some View {
        let avatarStage = AvatarStage.forAge(age)
        let build = AvatarBuild.forBMI(bmi, age: age)

        Button(action: onTap) {
            ZStack(alignment: .bottomLeading) {
                Canvas { context, size in
                    let grid = AvatarPixelArt.buildGrid(
                        stage: avatarStage,
                        build: build,
                        age: age,
                        health: health
                    )
                    AvatarPixelArt.draw(grid, in: &context, size: size)
                }

                if generation >= 2 {
                    Text("П\(generation)")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppPalette.softYellow)
                        .padding(.horizontal, 3)
                        .padding(.vertical, 1)
                        .background(AppPalette.night.opacity(0.92))
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                        .overlay(
                            RoundedRectangle(cornerRadius: 3)
                                .stroke(AppPalette.amber.opacity(0.85), lineWidth: 0.75)
                        )
                        .padding(2)
                }
            }
            .frame(width: 46, height: 46)
            .background(AppPalette.night)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(AppPalette.amber, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Портрет персонажа")
    }
}

private enum PixelColor: UInt8, Equatable {
    case night, slate, steelDark, coldGrey, steelLight, softWhite
    case darkBrown, brick, ochre, skinLight, amber, softYellow
    case green, darkGreen, red, cyan

    var color: Color {
        switch self {
        case .night: return AppPalette.night
        case .slate: return AppPalette.slate
        case .steelDark: return AppPalette.steelDark
        case .coldGrey: return AppPalette.coldGrey
        case .steelLight: return AppPalette.steelLight
        case .softWhite: return AppPalette.softWhite
        case .darkBrown: return AppPalette.darkBrown
        case .brick: return AppPalette.brick
        case .ochre: return AppPalette.ochre
        case .skinLight: return AppPalette.skinLight
        case .amber: return AppPalette.amber
        case .softYellow: return AppPalette.softYellow
        case .green: return AppPalette.green
        case .darkGreen: return AppPalette.darkGreen
        case .red: return AppPalette.red
        case .cyan: return AppPalette.cyan
        }
    }
}

private struct PixelGrid {
    static let dim = 32
    var cells: [PixelColor?]

    init(fill: PixelColor? = nil) {
        self.cells = Array(repeating: fill, count: Self.dim * Self.dim)
    }

    subscript(x: Int, y: Int) -> PixelColor? {
        get {
            guard x >= 0, x < Self.dim, y >= 0, y < Self.dim else { return nil }
            return cells[y * Self.dim + x]
        }
        set {
            guard x >= 0, x < Self.dim, y >= 0, y < Self.dim else { return }
            cells[y * Self.dim + x] = newValue
        }
    }

    mutating func set(_ x: Int, _ y: Int, _ color: PixelColor) {
        self[x, y] = color
    }

    mutating func rect(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ color: PixelColor) {
        guard x0 <= x1, y0 <= y1 else { return }
        let loY = max(0, y0)
        let hiY = min(Self.dim - 1, y1)
        let loX = max(0, x0)
        let hiX = min(Self.dim - 1, x1)
        guard loX <= hiX, loY <= hiY else { return }
        for y in loY...hiY {
            let row = y * Self.dim
            for x in loX...hiX {
                cells[row + x] = color
            }
        }
    }

    mutating func ellipse(
        cx: Double,
        cy: Double,
        rx: Double,
        ry: Double,
        _ color: PixelColor,
        maxY: Int = 31
    ) {
        let safeRx = max(0.5, rx)
        let safeRy = max(0.5, ry)
        let limitY = min(Self.dim - 1, maxY)
        guard limitY >= 0 else { return }
        for y in 0...limitY {
            let dy = (Double(y) - cy) / safeRy
            let dy2 = dy * dy
            if dy2 > 1.0 { continue }
            let row = y * Self.dim
            for x in 0..<Self.dim {
                let dx = (Double(x) - cx) / safeRx
                if dx * dx + dy2 <= 1.0 {
                    cells[row + x] = color
                }
            }
        }
    }

    mutating func applyOutline(_ outlineColor: PixelColor) {
        let snapshot = cells
        for y in 0..<Self.dim {
            let row = y * Self.dim
            for x in 0..<Self.dim {
                if snapshot[row + x] != nil { continue }
                let hasNeighbor =
                    (x > 0 && snapshot[row + x - 1] != nil) ||
                    (x + 1 < Self.dim && snapshot[row + x + 1] != nil) ||
                    (y > 0 && snapshot[(y - 1) * Self.dim + x] != nil) ||
                    (y + 1 < Self.dim && snapshot[(y + 1) * Self.dim + x] != nil)
                if hasNeighbor {
                    cells[row + x] = outlineColor
                }
            }
        }
    }

    func composited(over background: PixelGrid) -> PixelGrid {
        var result = background
        for i in 0..<cells.count {
            if let px = cells[i] {
                result.cells[i] = px
            }
        }
        return result
    }
}

private enum AvatarPixelArt {
    static func buildGrid(
        stage: AvatarStage,
        build: AvatarBuild,
        age: Int,
        health: Int
    ) -> PixelGrid {
        let bg = buildBackdrop(stage: stage)
        var fg = PixelGrid()

        let cx = 15.5
        let rxOff: Double
        let shOff: Double
        let neckOff: Int
        switch build {
        case .thin:
            rxOff = -1.1
            shOff = -2.2
            neckOff = -1
        case .normal:
            rxOff = 0.0
            shOff = 0.0
            neckOff = 0
        case .heavy:
            rxOff = 1.8
            shOff = 2.8
            neckOff = 1
        }

        let baseRx: Double
        let ry: Double
        let cy: Double
        let baseSh: Double
        let shTop: Int
        let baseNeck: Int
        let shirtColor: PixelColor

        switch stage {
        case .infant:
            baseRx = 6.2; ry = 5.8; cy = 16.5; baseSh = 8.2; shTop = 24; baseNeck = 1; shirtColor = .softWhite
        case .child:
            baseRx = 5.9; ry = 6.0; cy = 15.5; baseSh = 9.0; shTop = 23; baseNeck = 1; shirtColor = .green
        case .teen:
            baseRx = 5.6; ry = 6.2; cy = 14.5; baseSh = 10.0; shTop = 23; baseNeck = 2; shirtColor = .cyan
        case .adult:
            baseRx = 5.8; ry = 6.4; cy = 14.0; baseSh = 11.2; shTop = 23; baseNeck = 2; shirtColor = .ochre
        case .elder:
            baseRx = 5.8; ry = 6.4; cy = 15.0; baseSh = 10.2; shTop = 23; baseNeck = 2; shirtColor = .brick
        }

        let rx = baseRx + rxOff
        let shW = min(14.5, max(6.0, baseSh + shOff))
        let neckH = max(1, min(3, baseNeck + neckOff))
        let faceHalf = Int(rx.rounded())
        let faceLeft = 16 - faceHalf
        let faceRight = 15 + faceHalf
        let shHalf = Int(shW.rounded())
        let shLeft = max(1, 16 - shHalf)
        let shRight = min(30, 15 + shHalf)

        // Shoulders & torso
        fg.ellipse(cx: cx, cy: Double(shTop) + 6.0, rx: shW, ry: 8.0, shirtColor)
        fg.rect(shLeft, shTop + 6, shRight, 31, shirtColor)

        // Neck (drawn before collar trim so garments wrap cleanly around the neck)
        let neckTop = Int((cy + ry - 1.5).rounded())
        let neckBottom = stage == .infant ? shTop - 1 : shTop
        fg.rect(15 - neckH, neckTop, 16 + neckH, neckBottom, .ochre)
        if neckH >= 2 {
            fg.rect(15 - neckH + 1, neckTop, 16 + neckH - 1, neckBottom, .skinLight)
        }

        // Stage-specific collars, swaddle & outfits
        switch stage {
        case .infant:
            fg.ellipse(cx: cx, cy: Double(shTop) + 1.5, rx: max(5.5, shW - 0.8), ry: 3.2, .softWhite)
            fg.rect(shLeft + 1, shTop + 3, shRight - 1, shTop + 4, .amber)
            fg.rect(shLeft + 2, shTop + 5, shRight - 2, shTop + 6, .cyan)
        case .child:
            fg.rect(15 - neckH - 1, shTop + 1, 16 + neckH + 1, shTop + 2, .darkGreen)
            fg.rect(shLeft + 2, shTop + 5, shRight - 2, shTop + 6, .softYellow)
        case .teen:
            fg.rect(15 - neckH - 2, shTop, 16 + neckH + 2, shTop + 2, .cyan)
            fg.rect(15 - neckH, shTop + 1, 16 + neckH, shTop + 2, .steelDark)
            fg.rect(13, shTop + 3, 13, shTop + 6, .softWhite)
            fg.rect(18, shTop + 3, 18, shTop + 6, .softWhite)
        case .adult:
            // Inner shirt V-collar framed by brick jacket lapels
            fg.rect(15 - neckH, shTop + 1, 16 + neckH, shTop + 1, .softWhite)
            fg.rect(15 - max(1, neckH - 1), shTop + 2, 16 + max(1, neckH - 1), shTop + 2, .softWhite)
            fg.rect(15, shTop + 3, 16, shTop + 3, .softWhite)
            fg.rect(15 - neckH - 1, shTop + 1, 15 - neckH, 31, .brick)
            fg.rect(16 + neckH, shTop + 1, 16 + neckH + 1, 31, .brick)
            fg.rect(15, shTop + 4, 16, 31, .brick)
        case .elder:
            // Crisp shirt collar & brick cardigan with dark placket + warm buttons
            fg.rect(15 - neckH, shTop + 1, 16 + neckH, shTop + 2, .softWhite)
            fg.rect(15, shTop + 3, 16, 31, .darkBrown)
            fg.set(15, shTop + 4, .softYellow)
            fg.set(15, shTop + 7, .softYellow)
        }

        // Symmetric ears
        let earY = Int(cy)
        fg.rect(faceLeft - 1, earY - 1, faceLeft - 1, earY + 1, .ochre)
        fg.rect(faceRight + 1, earY - 1, faceRight + 1, earY + 1, .ochre)

        // Head base & BMI build contouring
        fg.ellipse(cx: cx, cy: cy, rx: rx, ry: ry, .skinLight)
        switch build {
        case .thin:
            // Subtle hollow cheek contours for lean face
            let chY = Int(cy) + 1
            fg.rect(faceLeft + 1, chY, faceLeft + 1, chY + 1, .ochre)
            fg.rect(faceRight - 1, chY, faceRight - 1, chY + 1, .ochre)
        case .normal:
            // Subtle balanced chin shade
            fg.rect(14, Int((cy + ry - 0.5).rounded()), 17, Int((cy + ry - 0.5).rounded()), .ochre)
        case .heavy:
            // Fuller lower cheeks & double-chin arc
            fg.ellipse(cx: cx, cy: cy + 2.0, rx: rx * 0.96, ry: ry * 0.72, .skinLight)
            let chinY = Int((cy + ry).rounded())
            fg.rect(13, chinY, 18, chinY, .ochre)
            fg.rect(faceLeft + 1, Int(cy) + 2, faceLeft + 2, Int(cy) + 2, .ochre)
            fg.rect(faceRight - 2, Int(cy) + 2, faceRight - 1, Int(cy) + 2, .ochre)
        }

        // Hair & stage headwear
        switch stage {
        case .infant:
            fg.ellipse(cx: cx, cy: cy - ry + 0.5, rx: 2.6, ry: 1.4, .ochre)
            fg.rect(15, 9, 16, 10, .ochre)
            fg.set(16, 8, .darkBrown)
            fg.set(17, 9, .darkBrown)
        case .child:
            // Small cap + warm hair tuft peeking underneath
            fg.ellipse(cx: cx, cy: 9.8, rx: rx + 0.3, ry: 2.8, .brick, maxY: 10)
            fg.rect(12, 8, 19, 8, .ochre)
            fg.rect(faceLeft, 11, faceRight + 1, 11, .amber)
            fg.rect(faceLeft, 12, faceRight + 2, 12, .amber)
            fg.rect(faceLeft, 13, faceLeft + 1, 14, .darkBrown)
            fg.rect(faceRight - 1, 13, faceRight, 14, .darkBrown)
            fg.set(13, 13, .darkBrown)
            fg.set(14, 13, .darkBrown)
            fg.set(17, 13, .darkBrown)
        case .teen:
            // Tousled hair with diagonal bangs & brick highlight
            fg.ellipse(cx: cx, cy: 9.6, rx: rx + 0.8, ry: 3.2, .darkBrown, maxY: 11)
            for tx in [12, 13, 15, 16, 18, 19] { fg.set(tx, 7, .darkBrown) }
            fg.set(13, 6, .darkBrown)
            fg.set(16, 6, .darkBrown)
            fg.set(18, 6, .darkBrown)
            let bangStart = max(faceLeft + 1, 10)
            for i in 0..<5 {
                let bx = bangStart + i * 2
                if bx + 1 <= faceRight {
                    fg.rect(bx, 10, bx + 1, 11 + (i % 2), .darkBrown)
                }
            }
            fg.rect(faceLeft, 11, faceLeft + 1, 14, .darkBrown)
            fg.rect(faceRight - 1, 11, faceRight, 14, .darkBrown)
            fg.rect(13, 8, 18, 8, .brick)
        case .adult:
            // Structured dark hair + light grey temples if age >= 45
            fg.ellipse(cx: cx, cy: 9.2, rx: rx + 0.5, ry: 2.8, .darkBrown, maxY: 11)
            fg.rect(faceLeft, 11, faceLeft + 1, 14, .darkBrown)
            fg.rect(faceRight - 1, 11, faceRight, 14, .darkBrown)
            fg.rect(13, 8, 18, 8, .coldGrey)
            if age >= 45 {
                fg.rect(faceLeft, 12, faceLeft + 1, 14, .steelLight)
                fg.rect(faceRight - 1, 12, faceRight, 14, .steelLight)
                fg.set(14, 8, .steelLight)
                fg.set(17, 8, .steelLight)
            }
        case .elder:
            // Full silver-white hair + subtle forehead wrinkle
            fg.ellipse(cx: cx, cy: 10.2, rx: rx + 0.5, ry: 2.6, .softWhite, maxY: 11)
            fg.rect(faceLeft, 11, faceLeft + 1, 13, .steelLight)
            fg.rect(faceRight - 1, 11, faceRight, 13, .steelLight)
            fg.rect(12, 10, 19, 10, .steelLight)
            fg.rect(13, 12, 18, 12, .ochre)
        }

        // Eyes, brows, glasses, nose & expression (tired when health < 30)
        let tired = health < 30
        switch stage {
        case .infant:
            if tired {
                fg.rect(12, 16, 13, 16, .ochre)
                fg.rect(18, 16, 19, 16, .ochre)
                fg.rect(12, 17, 13, 17, .night)
                fg.rect(18, 17, 19, 17, .night)
            } else {
                fg.rect(12, 16, 13, 17, .night)
                fg.rect(18, 16, 19, 17, .night)
                fg.set(12, 16, .softWhite)
                fg.set(18, 16, .softWhite)
            }
            // Rosy baby cheeks
            fg.rect(11, 18, 12, 18, .ochre)
            fg.rect(19, 18, 20, 18, .ochre)
            if tired {
                fg.rect(15, 19, 16, 19, .brick)
                fg.set(14, 20, .brick)
                fg.set(17, 20, .brick)
            } else {
                // Crisp pacifier
                fg.rect(14, 19, 17, 19, .cyan)
                fg.rect(15, 20, 16, 20, .amber)
            }

        case .elder:
            // White eyebrows
            fg.rect(11, 13, 14, 13, .softWhite)
            fg.rect(17, 13, 20, 13, .softWhite)
            // Clear 3x2 lens interiors before drawing frames & pupils
            fg.rect(11, 15, 13, 16, .skinLight)
            fg.rect(18, 15, 20, 16, .skinLight)
            // Thin dark glasses frames + bridge
            for gx in [10, 17] {
                fg.rect(gx, 14, gx + 4, 14, .night)
                fg.rect(gx, 17, gx + 4, 17, .night)
                fg.rect(gx, 15, gx, 16, .night)
                fg.rect(gx + 4, 15, gx + 4, 16, .night)
            }
            fg.rect(15, 15, 16, 15, .night)
            if tired {
                fg.rect(11, 15, 13, 15, .ochre)
                fg.rect(18, 15, 20, 15, .ochre)
                fg.set(12, 16, .night)
                fg.set(19, 16, .night)
            } else {
                fg.set(11, 15, .softWhite)
                fg.set(12, 15, .night)
                fg.set(12, 16, .night)
                fg.set(18, 15, .softWhite)
                fg.set(19, 15, .night)
                fg.set(19, 16, .night)
            }
            // Nose, cheek creases & mouth
            fg.rect(15, 17, 16, 18, .ochre)
            fg.set(12, 19, .ochre)
            fg.set(19, 19, .ochre)
            fg.rect(14, 19, 17, 19, .brick)
            if tired {
                fg.set(13, 20, .brick)
                fg.set(18, 20, .brick)
            }

        case .child, .teen, .adult:
            let ey = stage == .child ? 15 : 14
            if tired {
                // Slightly slanted worried brows & heavy eyelids
                fg.rect(12, ey - 1, 13, ey - 1, .darkBrown)
                fg.set(11, ey, .darkBrown)
                fg.rect(18, ey - 1, 19, ey - 1, .darkBrown)
                fg.set(20, ey, .darkBrown)
                fg.rect(12, ey, 13, ey, .ochre)
                fg.rect(18, ey, 19, ey, .ochre)
                fg.rect(12, ey + 1, 13, ey + 1, .night)
                fg.rect(18, ey + 1, 19, ey + 1, .night)
            } else {
                fg.rect(12, ey - 1, 14, ey - 1, .darkBrown)
                fg.rect(17, ey - 1, 19, ey - 1, .darkBrown)
                fg.rect(12, ey, 13, ey + 1, .night)
                fg.rect(18, ey, 19, ey + 1, .night)
                if stage == .child {
                    fg.set(12, ey, .softWhite)
                    fg.set(18, ey, .softWhite)
                }
            }
            fg.rect(15, ey + 2, 16, ey + 2, .ochre)
            let my = stage == .child ? 19 : 18
            fg.rect(14, my, 17, my, .brick)
            if tired {
                fg.set(13, my + 1, .brick)
                fg.set(18, my + 1, .brick)
            } else if stage == .child {
                fg.set(13, my - 1, .brick)
                fg.set(18, my - 1, .brick)
            } else if stage == .teen {
                fg.set(18, my - 1, .brick)
            }
        }

        fg.applyOutline(.night)
        return fg.composited(over: bg)
    }

    private static func buildBackdrop(stage: AvatarStage) -> PixelGrid {
        switch stage {
        case .infant:
            var bg = PixelGrid(fill: .darkBrown)
            bg.rect(0, 22, 31, 31, .brick)
            bg.rect(1, 1, 30, 1, .brick)
            return bg
        case .child:
            var bg = PixelGrid(fill: .coldGrey)
            bg.rect(0, 22, 31, 31, .steelDark)
            bg.rect(1, 1, 30, 1, .steelLight)
            return bg
        case .teen:
            var bg = PixelGrid(fill: .steelDark)
            bg.rect(0, 22, 31, 31, .slate)
            bg.rect(1, 1, 30, 1, .coldGrey)
            return bg
        case .adult:
            var bg = PixelGrid(fill: .slate)
            bg.rect(0, 22, 31, 31, .night)
            bg.rect(1, 1, 30, 1, .steelDark)
            return bg
        case .elder:
            var bg = PixelGrid(fill: .brick)
            bg.rect(0, 17, 31, 20, .ochre)
            bg.rect(0, 21, 31, 21, .amber)
            bg.rect(0, 22, 31, 31, .darkBrown)
            bg.rect(1, 1, 30, 1, .darkBrown)
            return bg
        }
    }

    static func draw(_ grid: PixelGrid, in context: inout GraphicsContext, size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        let dim = PixelGrid.dim
        let cellW = size.width / CGFloat(dim)
        let cellH = size.height / CGFloat(dim)

        for y in 0..<dim {
            let py0 = (CGFloat(y) * cellH).rounded(.down)
            let py1 = (CGFloat(y + 1) * cellH).rounded(.down)
            let ph = max(1, py1 - py0)

            var x = 0
            while x < dim {
                guard let token = grid[x, y] else {
                    x += 1
                    continue
                }
                var runEnd = x + 1
                while runEnd < dim && grid[runEnd, y] == token {
                    runEnd += 1
                }
                let px0 = (CGFloat(x) * cellW).rounded(.down)
                let px1 = (CGFloat(runEnd) * cellW).rounded(.down)
                let pw = max(1, px1 - px0)
                context.fill(
                    Path(CGRect(x: px0, y: py0, width: pw, height: ph)),
                    with: .color(token.color)
                )
                x = runEnd
            }
        }
    }
}

// MARK: - Ending Life Graph Chart (Stats & Body Modes)

struct LifeGraphView: View {
    let points: [YearlyHistoryPoint]
    let mode: LifeGraphMode

    var body: some View {
        VStack(spacing: 4) {
            legendRow

            ZStack {
                Canvas { context, size in
                    drawChart(in: &context, size: size)
                }

                if points.isEmpty {
                    Text("Нет данных графика")
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(AppPalette.steelLight)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if !points.isEmpty {
                axisRow
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(AppPalette.night)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(AppPalette.steelDark, lineWidth: 1.5)
        )
    }

    private var legendRow: some View {
        HStack(spacing: 12) {
            switch mode {
            case .stats:
                legendItem(color: AppPalette.green, label: "Здор.")
                legendItem(color: AppPalette.cyan, label: "Расс.")
                legendItem(color: AppPalette.amber, label: "Деньги")
            case .body:
                legendItem(color: AppPalette.green, label: "Рост (см)")
                legendItem(color: AppPalette.skinLight, label: "Вес (кг)")
            }
            Spacer(minLength: 0)
        }
    }

    private func legendItem(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            Rectangle()
                .fill(color)
                .frame(width: 8, height: 4)
            Text(label)
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .foregroundStyle(color)
                .lineLimit(1)
        }
    }

    private var axisRow: some View {
        let minAge = points.map(\.age).min() ?? 0
        let maxAge = points.map(\.age).max() ?? minAge
        let midAge = Int(((Double(minAge) + Double(maxAge)) * 0.5).rounded())

        return HStack {
            Text("\(minAge)л")
            Spacer()
            if points.count >= 2 {
                Text("\(midAge)л")
                Spacer()
                Text("\(maxAge)л")
            }
        }
        .font(.system(size: 10, weight: .medium, design: .monospaced))
        .foregroundStyle(AppPalette.steelLight)
    }

    private func drawChart(in context: inout GraphicsContext, size: CGSize) {
        guard size.width > 8, size.height > 8 else { return }

        let padX: CGFloat = 4
        let padY: CGFloat = 4
        let plotW = max(10, size.width - padX * 2)
        let plotH = max(10, size.height - padY * 2)

        // 4x4 gridlines matching Android LifeGraph aesthetic
        for gi in 0...4 {
            let gy = (padY + plotH * CGFloat(gi) / 4.0).rounded()
            context.stroke(Path { p in
                p.move(to: CGPoint(x: padX, y: gy))
                p.addLine(to: CGPoint(x: padX + plotW, y: gy))
            }, with: .color(AppPalette.steelDark.opacity(0.55)), lineWidth: 1)
        }
        for gxIndex in 0...4 {
            let gx = (padX + plotW * CGFloat(gxIndex) / 4.0).rounded()
            context.stroke(Path { p in
                p.move(to: CGPoint(x: gx, y: padY))
                p.addLine(to: CGPoint(x: gx, y: padY + plotH))
            }, with: .color(AppPalette.steelDark.opacity(0.35)), lineWidth: 1)
        }

        guard !points.isEmpty else { return }

        let minAge = points.map(\.age).min() ?? 0
        let maxAge = points.map(\.age).max() ?? minAge

        switch mode {
        case .stats:
            drawSeries(
                in: &context,
                values: points.map { Double($0.health) },
                minValue: 0.0,
                maxValue: 100.0,
                color: AppPalette.green,
                minAge: minAge,
                maxAge: maxAge,
                padX: padX,
                padY: padY,
                plotW: plotW,
                plotH: plotH
            )
            drawSeries(
                in: &context,
                values: points.map { Double($0.mind) },
                minValue: 0.0,
                maxValue: 100.0,
                color: AppPalette.cyan,
                minAge: minAge,
                maxAge: maxAge,
                padX: padX,
                padY: padY,
                plotW: plotW,
                plotH: plotH
            )
            drawSeries(
                in: &context,
                values: points.map { Double($0.money) },
                minValue: 0.0,
                maxValue: 100.0,
                color: AppPalette.amber,
                minAge: minAge,
                maxAge: maxAge,
                padX: padX,
                padY: padY,
                plotW: plotW,
                plotH: plotH
            )
        case .body:
            drawSeries(
                in: &context,
                values: points.map(\.heightCm),
                minValue: 45.0,
                maxValue: 195.0,
                color: AppPalette.green,
                minAge: minAge,
                maxAge: maxAge,
                padX: padX,
                padY: padY,
                plotW: plotW,
                plotH: plotH
            )
            drawSeries(
                in: &context,
                values: points.map(\.weightKg),
                minValue: 3.0,
                maxValue: 130.0,
                color: AppPalette.skinLight,
                minAge: minAge,
                maxAge: maxAge,
                padX: padX,
                padY: padY,
                plotW: plotW,
                plotH: plotH
            )
        }
    }

    private func drawSeries(
        in context: inout GraphicsContext,
        values: [Double],
        minValue: Double,
        maxValue: Double,
        color: Color,
        minAge: Int,
        maxAge: Int,
        padX: CGFloat,
        padY: CGFloat,
        plotW: CGFloat,
        plotH: CGFloat
    ) {
        guard !values.isEmpty else { return }

        let spanV = max(1.0, maxValue - minValue)
        let ageSpan = maxAge - minAge
        let count = values.count

        var coords: [CGPoint] = []
        coords.reserveCapacity(count)

        for idx in 0..<count {
            let clamped = min(max(values[idx], minValue), maxValue)
            let xFraction: Double
            if count == 1 {
                xFraction = 0.0
            } else if ageSpan > 0 {
                xFraction = Double(points[idx].age - minAge) / Double(ageSpan)
            } else {
                xFraction = Double(idx) / Double(count - 1)
            }
            let px = padX + CGFloat(min(max(xFraction, 0.0), 1.0)) * plotW
            let py = padY + plotH - CGFloat((clamped - minValue) / spanV) * plotH
            coords.append(CGPoint(x: px, y: py))
        }

        if coords.count == 1 {
            let pt = coords[0]
            let dotRect = CGRect(
                x: (pt.x - 2.5).rounded(),
                y: (pt.y - 2.5).rounded(),
                width: 5,
                height: 5
            )
            context.fill(Path(dotRect), with: .color(color))
        } else {
            var linePath = Path()
            linePath.move(to: coords[0])
            for pt in coords.dropFirst() {
                linePath.addLine(to: pt)
            }
            context.stroke(
                linePath,
                with: .color(color),
                style: StrokeStyle(lineWidth: 2, lineCap: .square, lineJoin: .miter)
            )
            if let last = coords.last {
                let endDot = CGRect(
                    x: (last.x - 2.0).rounded(),
                    y: (last.y - 2.0).rounded(),
                    width: 4,
                    height: 4
                )
                context.fill(Path(endDot), with: .color(color))
            }
        }
    }
}

// MARK: - v1.5.0 Pixel-Art Relic Icons (12 Heirlooms)

struct RelicIconView: View {
    let relicID: String
    var size: CGFloat = 24

    var body: some View {
        let symbol: (String, Color) = {
            switch relicID {
            case "old_photo": return ("photo.fill", AppPalette.skinLight)
            case "scratched_watch": return ("clock.fill", AppPalette.amber)
            case "worn_diary": return ("book.closed.fill", AppPalette.ochre)
            case "gold_ring": return ("circle.circle.fill", AppPalette.softYellow)
            case "broken_charm": return ("shield.slash.fill", AppPalette.steelLight)
            case "copper_key": return ("key.fill", AppPalette.skinLight)
            case "unaddressed_letter": return ("envelope.fill", AppPalette.softWhite)
            case "glass_marble": return ("drop.circle.fill", AppPalette.cyan)
            case "silver_spoon": return ("fork.knife", AppPalette.softWhite)
            case "pocket_compass": return ("safari.fill", AppPalette.amber)
            case "old_ticket": return ("ticket.fill", AppPalette.green)
            case "wool_scarf": return ("wind", AppPalette.red)
            default: return ("sparkles", AppPalette.amber)
            }
        }()

        ZStack {
            RoundedRectangle(cornerRadius: 4)
                .fill(AppPalette.night)
            Image(systemName: symbol.0)
                .font(.system(size: size * 0.56, weight: .bold))
                .foregroundColor(symbol.1)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - v1.5.0 Dynamic Atmosphere Overlay (Warmth / Vignette / Sepia / Grain / Dream)

struct AtmosphereOverlayView: View {
    let age: Int
    let mind: Int
    let enableFilmGrain: Bool
    let dreamMix: Double

    private var warmth: Double {
        if dreamMix > 0.5 { return 0.0 }
        if mind < 35 { return -0.08 }
        return age <= 11 ? 0.14 : 0.0
    }

    private var sepia: Double {
        dreamMix > 0.5 ? 0.0 : (age >= 60 ? 0.26 : 0.0)
    }

    private var vignetteStrength: Double {
        if dreamMix > 0.5 { return 0.50 }
        if mind < 35 { return 0.42 }
        return age <= 11 ? 0.10 : 0.15
    }

    var body: some View {
        ZStack {
            if warmth > 0.01 {
                AppPalette.amber.opacity(warmth * 0.35)
            } else if warmth < -0.01 {
                AppPalette.steelDark.opacity(abs(warmth) * 1.4)
            }
            if sepia > 0.01 {
                Color(hex: 0x704214).opacity(sepia * 0.48)
            }
            if enableFilmGrain && age >= 60 && dreamMix < 0.5 {
                Canvas { context, size in
                    var seed: UInt64 = 1234567
                    let step: CGFloat = 6
                    var y: CGFloat = 0
                    while y < size.height {
                        var x: CGFloat = 0
                        while x < size.width {
                            seed = seed &* 6364136223846793005 &+ 1442695040888963407
                            if (seed >> 60) == 0 {
                                context.fill(
                                    Path(CGRect(x: x, y: y, width: 2, height: 2)),
                                    with: .color(Color.white.opacity(0.06))
                                )
                            }
                            x += step
                        }
                        y += step
                    }
                }
            }
            RadialGradient(
                gradient: Gradient(colors: [
                    Color.clear,
                    AppPalette.night.opacity(vignetteStrength),
                ]),
                center: .center,
                startRadius: 140,
                endRadius: 520
            )
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

