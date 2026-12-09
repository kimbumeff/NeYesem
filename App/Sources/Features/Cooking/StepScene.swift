import NeYesemCore
import SwiftUI

/// Draws one frame of a step picture in a square of side `unit` (cooking-step-visuals.md, Look).
/// Props are `inkSoft` hairlines on the dark stove surface; the only picture is the subject photo
/// on its round plate. No gradients, no shadows; steam, grains and water are low-opacity `ink`.
/// Every scene is a pure function of `phase` (0…1, one loop), so loops are seamless and the
/// Reduce Motion frame is just a fixed phase.
struct StepScene {
    let unit: CGFloat
    let subject: GraphicsContext.ResolvedImage?
    let phase: Double
    let timerProgress: Double?

    private static let hairline: CGFloat = 1.5
    private static let thinLine: CGFloat = 1

    func draw(_ action: CookAction, in context: inout GraphicsContext) {
        switch action {
        case .chop: chop(&context)
        case .grate: grate(&context)
        case .peel: peel(&context)
        case .saute: saute(&context)
        case .simmer: simmer(&context)
        case .boil: boil(&context)
        case .oven: oven(&context)
        case .stir: stir(&context)
        case .whisk: whisk(&context)
        case .add: add(&context)
        case .season: season(&context)
        case .drain: drain(&context)
        case .flip: flip(&context)
        case .rest: rest(&context)
        case .dough: dough(&context)
        case .melt: melt(&context)
        case .char: char(&context)
        case .plate: plate(&context)
        case .still: drawSubject(&context, at: point(0.5, 0.5), radius: unit * 0.34)
        }
    }

    // MARK: Actions

    /// Board; a knife drops four times, slices separate, then slide back together for the loop.
    private func chop(_ context: inout GraphicsContext) {
        board(&context)
        let center = point(0.42, 0.56)
        let radius = unit * 0.17
        let sliceWidth = unit * 0.055
        let step = phase * 4
        let index = min(Int(step), 3)
        let local = step - Double(index)
        let cuts = min(index + (local > 0.5 ? 1 : 0), 4)
        let regroup = CGFloat(phase > 0.9 ? 1 - (phase - 0.9) / 0.1 : 1)
        func cutX(_ count: Int) -> CGFloat { center.x + radius - CGFloat(count) * sliceWidth }

        // The uncut part, then each slice pushed right.
        drawSubject(&context, at: center, radius: radius,
                    clip: CGRect(x: center.x - radius, y: center.y - radius,
                                 width: cutX(cuts) - (center.x - radius), height: radius * 2))
        for slice in 0..<cuts {
            let spacing: CGFloat = CGFloat(cuts - slice) * unit * 0.02 + unit * 0.01
            let shift = spacing * regroup
            let strip = CGRect(x: cutX(slice + 1), y: center.y - radius, width: sliceWidth, height: radius * 2)
            drawSubject(&context, at: center, radius: radius, clip: strip, offset: CGSize(width: shift, height: 0))
        }

        // Knife: blade edge on the next cut line, down on the first half of each chop.
        let down = CGFloat(local < 0.5 ? ease(local * 2) : 1 - ease((local - 0.5) * 2))
        let edgeX = cutX(min(index + 1, 4)) + unit * 0.004
        let travel: CGFloat = radius * 1.6 + unit * 0.12
        let tipY = center.y - radius - unit * 0.12 + travel * down
        let bladeTop = tipY - unit * 0.3
        var blade = Path()
        blade.move(to: CGPoint(x: edgeX, y: tipY))
        blade.addLine(to: CGPoint(x: edgeX, y: bladeTop))
        blade.addLine(to: CGPoint(x: edgeX + unit * 0.06, y: bladeTop))
        blade.addLine(to: CGPoint(x: edgeX + unit * 0.06, y: tipY - unit * 0.08))
        blade.closeSubpath()
        context.fill(blade, with: .color(Color.paper))
        context.stroke(blade, with: .color(Color.ink), lineWidth: Self.hairline)
        let handle = CGRect(x: edgeX + unit * 0.01, y: bladeTop - unit * 0.14, width: unit * 0.04, height: unit * 0.14)
        context.fill(Path(roundedRect: handle, cornerRadius: unit * 0.01), with: .color(Color.inkSoft))
    }

    /// Grater; the subject slides up and down its face, shreds fall onto a plate.
    private func grate(_ context: inout GraphicsContext) {
        let plateRect = CGRect(x: unit * 0.2, y: unit * 0.74, width: unit * 0.6, height: unit * 0.14)
        context.stroke(Path(ellipseIn: plateRect), with: .color(Color.inkSoft), lineWidth: Self.hairline)
        var grater = Path()
        grater.move(to: point(0.39, 0.12))
        grater.addLine(to: point(0.61, 0.12))
        grater.addLine(to: point(0.67, 0.66))
        grater.addLine(to: point(0.33, 0.66))
        grater.closeSubpath()
        context.stroke(grater, with: .color(Color.inkSoft), lineWidth: Self.hairline)
        for row in 0..<7 {
            let y = unit * (0.18 + CGFloat(row) * 0.065)
            for column in 0..<3 {
                let x = unit * (0.43 + CGFloat(column) * 0.06)
                context.stroke(line(CGPoint(x: x, y: y), CGPoint(x: x + unit * 0.025, y: y)),
                               with: .color(Color.rule), lineWidth: Self.thinLine)
            }
        }
        for shred in 0..<12 {
            let t = CGFloat(fraction(phase * 2 + noise(shred, 1)))
            let drift: CGFloat = 0.1 * CGFloat(noise(shred, 3) - 0.5) * t
            let x: CGFloat = unit * (0.42 + 0.16 * CGFloat(noise(shred, 2)) + drift)
            let y: CGFloat = unit * (0.66 + 0.15 * t)
            let tilt: CGFloat = unit * 0.02 * CGFloat(noise(shred, 4) - 0.5)
            context.stroke(line(CGPoint(x: x, y: y), CGPoint(x: x + tilt, y: y + unit * 0.03)),
                           with: .color(Color.ink.opacity(0.7 * Double(1 - t))), lineWidth: 2)
        }
        let slide = 0.5 - 0.5 * cos(phase * 2 * .pi)
        drawSubject(&context, at: CGPoint(x: unit * 0.5, y: unit * (0.24 + 0.24 * CGFloat(slide))), radius: unit * 0.13)
    }

    /// A peel ribbon grows off the turning subject and falls away.
    private func peel(_ context: inout GraphicsContext) {
        let center = point(0.48, 0.5)
        let radius = unit * 0.21
        drawSubject(&context, at: center, radius: radius, rotation: .degrees(phase * 40))
        let grow = ease(min(phase / 0.75, 1))
        let fade = phase > 0.85 ? (1 - phase) / 0.15 : 1
        var ribbon = Path()
        let start = -0.35 * Double.pi
        let sweep = 1.4 * Double.pi * grow
        let samples = 40
        for sample in 0...samples {
            let t = Double(sample) / Double(samples)
            let angle = start + sweep * t
            let r = radius + unit * 0.02 + unit * 0.12 * CGFloat(t * grow)
            let p = CGPoint(x: center.x + r * CGFloat(cos(angle)), y: center.y + r * CGFloat(sin(angle)))
            if sample == 0 { ribbon.move(to: p) } else { ribbon.addLine(to: p) }
        }
        context.stroke(ribbon, with: .color(Color.mustard.opacity(0.85 * fade)),
                       style: StrokeStyle(lineWidth: unit * 0.018, lineCap: .round, lineJoin: .round))
        // Peeler at the cutting point.
        let cut = CGPoint(x: center.x + (radius + unit * 0.02) * CGFloat(cos(start)),
                          y: center.y + (radius + unit * 0.02) * CGFloat(sin(start)))
        context.stroke(line(cut, CGPoint(x: cut.x + unit * 0.16, y: cut.y - unit * 0.16)),
                       with: .color(Color.inkSoft), style: StrokeStyle(lineWidth: 4, lineCap: .round))
    }

    /// Pan from above; pieces hop, oil glints.
    private func saute(_ context: inout GraphicsContext) {
        let shake = unit * 0.006 * CGFloat(sin(phase * 2 * .pi))
        let center = CGPoint(x: unit * 0.46 + shake, y: unit * 0.52)
        pan(&context, center: center)
        glints(&context, center: center, count: 7)
        let spots: [(CGFloat, CGFloat)] = [(-0.12, -0.08), (0.1, -0.11), (0.0, 0.07), (-0.14, 0.13), (0.14, 0.1)]
        for (index, spot) in spots.enumerated() {
            let wave = max(0, sin((phase * 2 + noise(index, 5)) * 2 * .pi))
            let hop = CGFloat(wave * wave)
            drawSubject(&context,
                        at: CGPoint(x: center.x + unit * spot.0, y: center.y + unit * spot.1 - unit * 0.03 * hop),
                        radius: unit * 0.085 * (1 + 0.12 * hop),
                        rotation: .degrees(18 * sin((phase + noise(index, 6)) * 2 * .pi)))
        }
    }

    /// Pot with the lid ajar; slow steam out of the gap.
    private func simmer(_ context: inout GraphicsContext) {
        let center = point(0.5, 0.58)
        pot(&context, center: center)
        let bob = 1 + 0.02 * CGFloat(sin(phase * 2 * .pi))
        drawSubject(&context, at: CGPoint(x: center.x - unit * 0.1, y: center.y), radius: unit * 0.15 * bob)
        let lidCenter = CGPoint(x: center.x + unit * 0.09, y: center.y - unit * 0.03)
        let lid = Path(ellipseIn: square(lidCenter, unit * 0.29))
        context.fill(lid, with: .color(Color.paper))
        context.stroke(lid, with: .color(Color.inkSoft), lineWidth: Self.hairline)
        context.stroke(Path(ellipseIn: square(lidCenter, unit * 0.045)), with: .color(Color.inkSoft), lineWidth: Self.hairline)
        steam(&context, from: CGPoint(x: center.x - unit * 0.14, y: center.y - unit * 0.3), wisps: 3, rise: unit * 0.28)
    }

    /// Open pot; bubbles rise and pop around the subject.
    private func boil(_ context: inout GraphicsContext) {
        let center = point(0.5, 0.56)
        pot(&context, center: center)
        drawSubject(&context, at: CGPoint(x: center.x, y: center.y + unit * 0.01 * CGFloat(sin(phase * 4 * .pi))),
                    radius: unit * 0.16)
        for bubble in 0..<11 {
            let t = fraction(phase * 1.5 + noise(bubble, 7))
            let angle = noise(bubble, 8) * 2 * .pi
            let distance = unit * (0.19 + 0.09 * CGFloat(noise(bubble, 9)))
            let spot = CGPoint(x: center.x + distance * CGFloat(cos(angle)), y: center.y + distance * CGFloat(sin(angle)))
            let opacity = t < 0.8 ? 0.6 : (1 - t) * 3
            context.stroke(Path(ellipseIn: square(spot, unit * (0.008 + 0.025 * CGFloat(t)))),
                           with: .color(Color.ink.opacity(opacity)), lineWidth: Self.thinLine)
        }
        steam(&context, from: CGPoint(x: center.x, y: center.y - unit * 0.34), wisps: 2, rise: unit * 0.2)
    }

    /// Oven door; the window glows and the element pulses.
    private func oven(_ context: inout GraphicsContext) {
        let body = CGRect(x: unit * 0.1, y: unit * 0.1, width: unit * 0.8, height: unit * 0.8)
        context.stroke(Path(roundedRect: body, cornerRadius: unit * 0.03), with: .color(Color.inkSoft), lineWidth: Self.hairline)
        context.stroke(line(point(0.1, 0.22), point(0.9, 0.22)), with: .color(Color.rule), lineWidth: Self.thinLine)
        for knob in 0..<3 {
            let spot = CGPoint(x: unit * (0.62 + CGFloat(knob) * 0.09), y: unit * 0.16)
            context.stroke(Path(ellipseIn: square(spot, unit * 0.025)), with: .color(Color.inkSoft), lineWidth: Self.thinLine)
        }
        let window = CGRect(x: unit * 0.2, y: unit * 0.31, width: unit * 0.6, height: unit * 0.5)
        let glow = 0.5 - 0.5 * cos(phase * 2 * .pi)
        context.fill(Path(roundedRect: window, cornerRadius: unit * 0.04), with: .color(Color.mustard.opacity(0.06 + 0.08 * glow)))
        drawSubject(&context, at: point(0.5, 0.58), radius: unit * 0.15)
        context.stroke(line(point(0.27, 0.73), point(0.73, 0.73)), with: .color(Color.inkSoft), lineWidth: Self.hairline)
        var element = Path()
        element.move(to: point(0.26, 0.36))
        for zig in 1...12 {
            element.addLine(to: point(0.26 + 0.04 * CGFloat(zig), zig.isMultiple(of: 2) ? 0.36 : 0.39))
        }
        context.stroke(element, with: .color(Color.accent.opacity(0.35 + 0.5 * glow)), lineWidth: Self.hairline)
        context.stroke(Path(roundedRect: window, cornerRadius: unit * 0.04), with: .color(Color.inkSoft), lineWidth: Self.hairline)
    }

    /// Bowl; a spoon circles and the subject turns with it.
    private func stir(_ context: inout GraphicsContext) {
        let center = point(0.5, 0.54)
        bowl(&context, center: center)
        let angle = phase * 2 * .pi
        for (index, radius) in [0.25, 0.12].enumerated() {
            let start = Angle(radians: angle + Double(index) * .pi)
            var swirl = Path()
            swirl.addArc(center: center, radius: unit * CGFloat(radius), startAngle: start,
                         endAngle: Angle(radians: start.radians + 110 * .pi / 180), clockwise: false)
            context.stroke(swirl, with: .color(Color.ink.opacity(0.25)), style: StrokeStyle(lineWidth: Self.thinLine, lineCap: .round))
        }
        let drift = CGPoint(x: center.x + unit * 0.03 * CGFloat(cos(angle)), y: center.y + unit * 0.03 * CGFloat(sin(angle)))
        drawSubject(&context, at: drift, radius: unit * 0.17, rotation: .radians(angle / 3))
        let tip = CGPoint(x: center.x + unit * 0.2 * CGFloat(cos(angle)), y: center.y + unit * 0.2 * CGFloat(sin(angle)))
        spoon(&context, tip: tip)
    }

    /// Bowl; a whisk loops quickly over the subject, ripples spread.
    private func whisk(_ context: inout GraphicsContext) {
        let center = point(0.5, 0.56)
        bowl(&context, center: center)
        drawSubject(&context, at: center, radius: unit * 0.16)
        let angle = phase * 2 * .pi
        let head = CGPoint(x: center.x + unit * 0.06 * CGFloat(cos(angle)), y: center.y + unit * 0.06 * CGFloat(sin(angle)))
        for ring in 0..<2 {
            let t = fraction(phase + Double(ring) * 0.5)
            context.stroke(Path(ellipseIn: square(head, unit * (0.08 + 0.1 * CGFloat(t)))),
                           with: .color(Color.ink.opacity(0.35 * (1 - t))), lineWidth: Self.thinLine)
        }
        for wire in 0..<3 {
            context.drawLayer { layer in
                layer.translateBy(x: head.x, y: head.y)
                layer.rotate(by: .radians(Double(wire) * .pi / 3 + angle))
                layer.stroke(Path(ellipseIn: CGRect(x: -unit * 0.03, y: -unit * 0.1, width: unit * 0.06, height: unit * 0.2)),
                             with: .color(Color.ink), lineWidth: Self.thinLine)
            }
        }
        context.stroke(line(head, CGPoint(x: head.x + unit * 0.26, y: head.y - unit * 0.34)),
                       with: .color(Color.inkSoft), style: StrokeStyle(lineWidth: 5, lineCap: .round))
    }

    /// The subject drops into the pot; a ring splashes out.
    private func add(_ context: inout GraphicsContext) {
        let center = point(0.5, 0.64)
        pot(&context, center: center, radius: 0.3)
        let fall = ease(min(phase / 0.45, 1))
        let fadeIn = min(phase / 0.08, 1)
        let fadeOut = phase > 0.88 ? (1 - phase) / 0.12 : 1
        let y = unit * 0.12 + (center.y - unit * 0.12) * CGFloat(fall * fall)
        if phase > 0.42 && phase < 0.8 {
            let t = (phase - 0.42) / 0.38
            context.stroke(Path(ellipseIn: square(center, unit * (0.17 + 0.1 * CGFloat(t)))),
                           with: .color(Color.ink.opacity(0.45 * (1 - t))), lineWidth: Self.hairline)
            for drop in 0..<5 {
                let angle = -Double.pi / 2 + (Double(drop) - 2) * 0.45
                let distance = unit * (0.18 + 0.12 * CGFloat(t))
                let spot = CGPoint(x: center.x + distance * CGFloat(cos(angle)),
                                   y: center.y + distance * CGFloat(sin(angle)) + unit * 0.12 * CGFloat(t * t))
                context.fill(Path(ellipseIn: square(spot, unit * 0.008)), with: .color(Color.ink.opacity(0.6 * (1 - t))))
            }
        }
        drawSubject(&context, at: CGPoint(x: center.x, y: y), radius: unit * 0.15, opacity: fadeIn * fadeOut)
    }

    /// A pinch over the dish; grains fall and scatter.
    private func season(_ context: inout GraphicsContext) {
        let center = point(0.5, 0.62)
        plateRings(&context, center: center, radius: 0.32)
        drawSubject(&context, at: center, radius: unit * 0.18)
        let rub = unit * 0.006 * CGFloat(sin(phase * 6 * .pi))
        let pinch = CGPoint(x: unit * 0.5 + rub, y: unit * 0.15)
        for side in [-1.0, 1.0] {
            var finger = Path()
            let sign = CGFloat(side)
            finger.move(to: CGPoint(x: pinch.x + unit * 0.08 * sign, y: pinch.y - unit * 0.12))
            finger.addQuadCurve(to: CGPoint(x: pinch.x + unit * 0.01 * sign, y: pinch.y),
                                control: CGPoint(x: pinch.x + unit * 0.06 * sign, y: pinch.y - unit * 0.01))
            context.stroke(finger, with: .color(Color.inkSoft), style: StrokeStyle(lineWidth: 6, lineCap: .round))
        }
        for grain in 0..<24 {
            let t = fraction(phase + noise(grain, 10))
            let spread = unit * 0.3 * CGFloat(noise(grain, 11) - 0.5) * CGFloat(t)
            let landing = unit * (0.5 + 0.22 * CGFloat(noise(grain, 12)))
            let spot = CGPoint(x: pinch.x + spread, y: pinch.y + unit * 0.03 + (landing - pinch.y) * CGFloat(t))
            let opacity = t < 0.85 ? 0.85 : (1 - t) * 5.6
            context.fill(Path(ellipseIn: square(spot, unit * 0.0065)), with: .color(Color.ink.opacity(opacity)))
        }
    }

    /// Colander with the subject; drops fall from underneath.
    private func drain(_ context: inout GraphicsContext) {
        let shake = unit * 0.005 * CGFloat(sin(phase * 4 * .pi))
        let center = CGPoint(x: unit * 0.5 + shake, y: unit * 0.42)
        context.stroke(Path(ellipseIn: square(center, unit * 0.35)), with: .color(Color.inkSoft), lineWidth: Self.hairline)
        context.stroke(Path(ellipseIn: square(center, unit * 0.31)), with: .color(Color.rule), lineWidth: Self.thinLine)
        for hole in 0..<18 {
            let angle = Double(hole) / 18 * 2 * .pi
            let spot = CGPoint(x: center.x + unit * 0.27 * CGFloat(cos(angle)), y: center.y + unit * 0.27 * CGFloat(sin(angle)))
            context.fill(Path(ellipseIn: square(spot, unit * 0.007)), with: .color(Color.inkSoft))
        }
        drawSubject(&context, at: center, radius: unit * 0.17)
        for drop in 0..<9 {
            let t = fraction(phase * 1.2 + noise(drop, 13))
            let x = unit * (0.32 + 0.36 * CGFloat(noise(drop, 14)))
            let y = unit * (0.8 + 0.16 * CGFloat(t))
            let rect = CGRect(x: x - unit * 0.006, y: y - unit * 0.013, width: unit * 0.012, height: unit * 0.026)
            context.fill(Path(ellipseIn: rect), with: .color(Color.cobalt.opacity(0.75 * (1 - t))))
        }
    }

    /// The subject jumps and turns over once in the pan.
    private func flip(_ context: inout GraphicsContext) {
        let center = point(0.46, 0.54)
        pan(&context, center: center)
        glints(&context, center: center, count: 5)
        let turn = min(max((phase - 0.2) / 0.4, 0), 1)
        let arc = sin(turn * .pi)
        drawSubject(&context,
                    at: CGPoint(x: center.x, y: center.y - unit * 0.12 * CGFloat(arc)),
                    radius: unit * 0.19 * (1 + 0.15 * CGFloat(arc)),
                    scaleX: CGFloat(cos(turn * .pi)))
    }

    /// The dish waits on its plate; slow steam, and the timer as a thin cobalt ring.
    private func rest(_ context: inout GraphicsContext) {
        let center = point(0.5, 0.56)
        plateRings(&context, center: center, radius: 0.36)
        let breathe = 1 + 0.012 * CGFloat(sin(phase * 2 * .pi))
        drawSubject(&context, at: center, radius: unit * 0.24 * breathe)
        if let timerProgress {
            var ring = Path()
            ring.addArc(center: center, radius: unit * 0.42, startAngle: .degrees(-90),
                        endAngle: .degrees(-90 + 360 * min(max(timerProgress, 0), 1)), clockwise: false)
            context.stroke(ring, with: .color(Color.cobalt), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
        steam(&context, from: CGPoint(x: center.x, y: center.y - unit * 0.26), wisps: 2, rise: unit * 0.16)
    }

    /// Board; a dough ball flattens under a rolling pin and springs back.
    private func dough(_ context: inout GraphicsContext) {
        board(&context)
        let press = 0.5 - 0.5 * cos(phase * 2 * .pi)
        let center = point(0.5, 0.56)
        let rx = unit * 0.16 * (1 + 0.35 * CGFloat(press))
        let ry = unit * 0.15 * (1 + 0.12 * CGFloat(press))
        let blob = Path(ellipseIn: CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2))
        context.fill(blob, with: .color(Color.ink.opacity(0.88)))
        context.stroke(blob, with: .color(Color.inkSoft), lineWidth: Self.thinLine)
        let pinY = unit * (0.36 + 0.4 * CGFloat(press))
        let pin = CGRect(x: unit * 0.18, y: pinY - unit * 0.035, width: unit * 0.64, height: unit * 0.07)
        context.fill(Path(roundedRect: pin, cornerRadius: unit * 0.035), with: .color(Color.paper))
        context.stroke(Path(roundedRect: pin, cornerRadius: unit * 0.035), with: .color(Color.inkSoft), lineWidth: Self.hairline)
        for side in [0.08, 0.84] {
            let grip = CGRect(x: unit * CGFloat(side), y: pinY - unit * 0.02, width: unit * 0.08, height: unit * 0.04)
            context.fill(Path(roundedRect: grip, cornerRadius: unit * 0.02), with: .color(Color.inkSoft))
        }
    }

    /// A cube softens into a pool in the pan.
    private func melt(_ context: inout GraphicsContext) {
        let center = point(0.46, 0.52)
        pan(&context, center: center)
        let fade = phase < 0.08 ? phase / 0.08 : (phase > 0.9 ? (1 - phase) / 0.1 : 1)
        let soften = ease(min(phase / 0.75, 1))
        let pool = unit * (0.1 + 0.15 * CGFloat(soften))
        context.fill(Path(ellipseIn: square(center, pool)), with: .color(Color.mustard.opacity(0.22 * soften * fade)))
        let side = unit * 0.22 * (1 - 0.45 * CGFloat(soften))
        let cube = CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side)
        let shape = Path(roundedRect: cube, cornerRadius: side * (0.12 + 0.38 * CGFloat(soften)))
        context.drawLayer { layer in
            layer.opacity = fade
            layer.clip(to: shape)
            if let subject {
                layer.draw(subject, in: cube.insetBy(dx: -side * 0.2, dy: -side * 0.2))
            } else {
                layer.fill(shape, with: .color(Color.mustard))
            }
        }
    }

    /// The subject turns over a flame; its edge darkens.
    private func char(_ context: inout GraphicsContext) {
        let center = point(0.5, 0.54)
        context.stroke(Path(ellipseIn: square(center, unit * 0.34)), with: .color(Color.inkSoft), lineWidth: Self.hairline)
        for bar in 0..<4 {
            let angle = Double(bar) * .pi / 4
            let dx = unit * 0.34 * CGFloat(cos(angle))
            let dy = unit * 0.34 * CGFloat(sin(angle))
            context.stroke(line(CGPoint(x: center.x - dx, y: center.y - dy), CGPoint(x: center.x + dx, y: center.y + dy)),
                           with: .color(Color.rule), lineWidth: Self.thinLine)
        }
        for tongue in 0..<14 {
            let angle = Double(tongue) / 14 * 2 * .pi
            let flicker = 0.7 + 0.3 * sin((phase * 3 + noise(tongue, 15)) * 2 * .pi)
            let base = unit * 0.24
            let tip = base + unit * 0.07 * CGFloat(flicker)
            let spread = 0.12
            var flame = Path()
            flame.move(to: CGPoint(x: center.x + base * CGFloat(cos(angle - spread)), y: center.y + base * CGFloat(sin(angle - spread))))
            flame.addLine(to: CGPoint(x: center.x + tip * CGFloat(cos(angle)), y: center.y + tip * CGFloat(sin(angle))))
            flame.addLine(to: CGPoint(x: center.x + base * CGFloat(cos(angle + spread)), y: center.y + base * CGFloat(sin(angle + spread))))
            flame.closeSubpath()
            context.fill(flame, with: .color((tongue.isMultiple(of: 2) ? Color.accent : Color.mustard).opacity(0.85)))
        }
        let radius = unit * 0.2
        drawSubject(&context, at: center, radius: radius, rotation: .degrees(10 * sin(phase * 2 * .pi)))
        context.stroke(Path(ellipseIn: square(center, radius - unit * 0.02)),
                       with: .color(Color.paper.opacity(0.25 + 0.3 * (0.5 - 0.5 * cos(phase * 2 * .pi)))),
                       lineWidth: unit * 0.04)
    }

    /// The dish slides onto the plate; a few leaves of garnish land.
    private func plate(_ context: inout GraphicsContext) {
        let center = point(0.5, 0.52)
        plateRings(&context, center: center, radius: 0.38)
        let fade = phase < 0.06 ? phase / 0.06 : (phase > 0.9 ? (1 - phase) / 0.1 : 1)
        let arrive = ease(min(phase / 0.4, 1))
        let spot = CGPoint(x: center.x + unit * 0.3 * CGFloat(1 - arrive), y: center.y - unit * 0.34 * CGFloat(1 - arrive))
        drawSubject(&context, at: spot, radius: unit * 0.22 * (0.85 + 0.15 * CGFloat(arrive)), opacity: fade)
        for leaf in 0..<5 {
            let grow = ease(min(max((phase - 0.45 - Double(leaf) * 0.05) / 0.1, 0), 1)) * fade
            guard grow > 0 else { continue }
            let angle = -Double.pi / 2 + Double(leaf) * 0.5 - 1
            let position = CGPoint(x: center.x + unit * 0.27 * CGFloat(cos(angle)), y: center.y + unit * 0.27 * CGFloat(sin(angle)))
            context.drawLayer { layer in
                layer.translateBy(x: position.x, y: position.y)
                layer.rotate(by: .radians(angle))
                layer.scaleBy(x: CGFloat(grow), y: CGFloat(grow))
                layer.fill(Path(ellipseIn: CGRect(x: -unit * 0.025, y: -unit * 0.012, width: unit * 0.05, height: unit * 0.024)),
                           with: .color(Color.olive))
            }
        }
    }

    // MARK: Props

    private func board(_ context: inout GraphicsContext) {
        let rect = CGRect(x: unit * 0.08, y: unit * 0.31, width: unit * 0.84, height: unit * 0.5)
        context.stroke(Path(roundedRect: rect, cornerRadius: unit * 0.03), with: .color(Color.inkSoft), lineWidth: Self.hairline)
        context.stroke(Path(ellipseIn: square(point(0.86, 0.37), unit * 0.015)), with: .color(Color.inkSoft), lineWidth: Self.thinLine)
    }

    private func pan(_ context: inout GraphicsContext, center: CGPoint) {
        let handle = CGRect(x: center.x + unit * 0.36, y: center.y - unit * 0.025, width: unit * 0.16, height: unit * 0.05)
        context.stroke(Path(roundedRect: handle, cornerRadius: unit * 0.025), with: .color(Color.inkSoft), lineWidth: Self.hairline)
        context.stroke(Path(ellipseIn: square(center, unit * 0.36)), with: .color(Color.inkSoft), lineWidth: Self.hairline)
        context.stroke(Path(ellipseIn: square(center, unit * 0.32)), with: .color(Color.rule), lineWidth: Self.thinLine)
    }

    private func pot(_ context: inout GraphicsContext, center: CGPoint, radius: CGFloat = 0.34) {
        for side in [-1.0, 1.0] {
            let x = center.x + CGFloat(side) * unit * (radius + 0.03) - unit * 0.03
            let grip = CGRect(x: x, y: center.y - unit * 0.05, width: unit * 0.06, height: unit * 0.1)
            context.stroke(Path(roundedRect: grip, cornerRadius: unit * 0.02), with: .color(Color.inkSoft), lineWidth: Self.hairline)
        }
        context.stroke(Path(ellipseIn: square(center, unit * radius)), with: .color(Color.inkSoft), lineWidth: Self.hairline)
        context.stroke(Path(ellipseIn: square(center, unit * (radius - 0.03))), with: .color(Color.rule), lineWidth: Self.thinLine)
    }

    private func bowl(_ context: inout GraphicsContext, center: CGPoint) {
        context.stroke(Path(ellipseIn: square(center, unit * 0.36)), with: .color(Color.inkSoft), lineWidth: Self.hairline)
        context.stroke(Path(ellipseIn: square(center, unit * 0.31)), with: .color(Color.rule), lineWidth: Self.thinLine)
    }

    private func plateRings(_ context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        context.stroke(Path(ellipseIn: square(center, unit * radius)), with: .color(Color.inkSoft), lineWidth: Self.hairline)
        context.stroke(Path(ellipseIn: square(center, unit * (radius - 0.06))), with: .color(Color.rule), lineWidth: Self.thinLine)
    }

    private func spoon(_ context: inout GraphicsContext, tip: CGPoint) {
        context.stroke(line(tip, CGPoint(x: tip.x + unit * 0.24, y: tip.y - unit * 0.32)),
                       with: .color(Color.inkSoft), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        let head = Path(ellipseIn: CGRect(x: tip.x - unit * 0.04, y: tip.y - unit * 0.05, width: unit * 0.08, height: unit * 0.1))
        context.fill(head, with: .color(Color.paper))
        context.stroke(head, with: .color(Color.inkSoft), lineWidth: Self.hairline)
    }

    /// Short flickering strokes on hot oil.
    private func glints(_ context: inout GraphicsContext, center: CGPoint, count: Int) {
        for glint in 0..<count {
            let flicker = max(0, sin((phase * 3 + noise(glint, 16)) * 2 * .pi))
            let angle = noise(glint, 17) * 2 * .pi
            let distance = unit * 0.28 * CGFloat(noise(glint, 18))
            let spot = CGPoint(x: center.x + distance * CGFloat(cos(angle)), y: center.y + distance * CGFloat(sin(angle)))
            context.stroke(line(spot, CGPoint(x: spot.x + unit * 0.022, y: spot.y - unit * 0.01)),
                           with: .color(Color.ink.opacity(0.55 * flicker)), style: StrokeStyle(lineWidth: Self.thinLine, lineCap: .round))
        }
    }

    /// Wavy wisps that rise and fade.
    private func steam(_ context: inout GraphicsContext, from base: CGPoint, wisps: Int, rise: CGFloat) {
        for wisp in 0..<wisps {
            let t = fraction(phase + Double(wisp) / Double(wisps))
            let x = base.x + unit * 0.07 * CGFloat(wisp) - unit * 0.035 * CGFloat(wisps - 1)
            let bottom = base.y - rise * CGFloat(t) * 0.5
            var path = Path()
            let segments = 12
            for segment in 0...segments {
                let s = Double(segment) / Double(segments)
                let y = bottom - unit * 0.12 * CGFloat(s)
                let sway = unit * 0.015 * CGFloat(sin((s * 2 + t * 2) * .pi))
                let p = CGPoint(x: x + sway, y: y)
                if segment == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            let opacity = 0.35 * sin(t * .pi)
            context.stroke(path, with: .color(Color.ink.opacity(opacity)), style: StrokeStyle(lineWidth: Self.hairline, lineCap: .round))
        }
    }

    // MARK: Subject

    /// The ingredient photo on its round plate. Without artwork: an empty `raised` plate.
    private func drawSubject(
        _ context: inout GraphicsContext,
        at center: CGPoint,
        radius: CGFloat,
        rotation: Angle = .zero,
        scaleX: CGFloat = 1,
        opacity: Double = 1,
        clip: CGRect? = nil,
        offset: CGSize = .zero
    ) {
        guard opacity > 0, radius > 0 else { return }
        context.drawLayer { layer in
            layer.opacity = opacity
            layer.translateBy(x: offset.width, y: offset.height)
            if let clip { layer.clip(to: Path(clip)) }
            layer.translateBy(x: center.x, y: center.y)
            layer.rotate(by: rotation)
            layer.scaleBy(x: scaleX == 0 ? 0.001 : scaleX, y: 1)
            let rect = CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2)
            let disc = Path(ellipseIn: rect)
            layer.clip(to: disc)
            if let subject {
                layer.draw(subject, in: rect)
            } else {
                layer.fill(disc, with: .color(Color.raised))
            }
        }
    }

    // MARK: Geometry

    private func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: unit * x, y: unit * y) }

    private func square(_ center: CGPoint, _ radius: CGFloat) -> CGRect {
        CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
    }

    private func line(_ from: CGPoint, _ to: CGPoint) -> Path {
        var path = Path()
        path.move(to: from)
        path.addLine(to: to)
        return path
    }

    /// Smoothstep.
    private func ease(_ t: Double) -> Double { t * t * (3 - 2 * t) }

    private func fraction(_ value: Double) -> Double { value - floor(value) }

    /// Stable pseudo-random 0…1 per (index, salt), so particles keep their paths every loop.
    private func noise(_ index: Int, _ salt: Int) -> Double {
        fraction(sin(Double(index) * 12.9898 + Double(salt) * 78.233) * 43_758.5453)
    }
}
