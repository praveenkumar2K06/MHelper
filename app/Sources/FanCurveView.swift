// SPDX-License-Identifier: GPL-2.0
// Fan curves: one chart per fan and performance mode.
import SwiftUI

/// Temperatures rise, fan speeds never fall (the kext checks the same).
private let tempRange = 20...110
private let percentRange = 0...100

struct FanCurveSection: View {
    @EnvironmentObject var ctl: Controller
    @State private var expanded = false
    @State private var fan = Int(kAsusFanCPU)
    @State private var policy: Policy = .balanced
    @State private var curve: FanCurve?

    private var fans: [(id: Int, title: String)] {
        var list = [(id: Int, title: String)]()
        if ctl.features.contains(.cpuFanCurve) { list.append((Int(kAsusFanCPU), "CPU")) }
        if ctl.features.contains(.gpuFanCurve) { list.append((Int(kAsusFanGPU), "GPU")) }
        if ctl.features.contains(.midFanCurve) { list.append((Int(kAsusFanMid), "Mid")) }
        return list
    }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    expanded.toggle()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "chart.xyaxis.line")
                            .font(.system(size: 10, weight: .semibold))
                        Text("Fan curves").font(.caption.weight(.semibold))
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8, weight: .bold))
                            .rotationEffect(.degrees(expanded ? 180 : 0))
                    }
                    .foregroundStyle(.secondary)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(expanded ? "Hide fan curves" : "Show fan curves")
                if expanded { editor }
            }
        }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 8) {
            if fans.count > 1 {
                LiquidSegmented(items: fans.map(\.id), selection: fan, height: 22,
                                onSelect: { fan = $0 }, label: { id, selected in
                    segmentText(fans.first { $0.id == id }?.title ?? "", selected: selected)
                }, fitToLabels: true)
                .accessibilityLabel("Fan")
            }
            if ctl.features.contains(.thermal) {
                LiquidSegmented(items: Policy.uiOrder, selection: policy, height: 22,
                                onSelect: { policy = $0 }, label: { p, selected in
                    segmentText(p.title, selected: selected)
                }, fitToLabels: true)
                .accessibilityLabel("Mode")
            }
            if curve != nil {
                FanCurveChart(curve: Binding(get: { curve! }, set: { curve = $0 }))
                    .frame(height: 130)
                Text(curve!.isDefault ? "Firmware curve. Drag a point to change it."
                                      : "Custom curve, reapplied whenever this mode is set.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                if ctl.policy != policy {
                    Text("Takes effect when you switch to \(policy.title).")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Text("Too little fan at high temperatures can overheat the laptop.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button("Use firmware curve") {
                        ctl.clearFanCurve(fan: fan, policy: policy)
                        load()
                    }
                    .buttonStyle(AdaptiveGlassButtonStyle())
                    .controlSize(.small)
                    Spacer()
                    Button("Apply") {
                        if let curve { ctl.applyFanCurve(curve) }
                        load()
                    }
                    .buttonStyle(AdaptiveGlassProminentButtonStyle())
                    .controlSize(.small)
                    .keyboardShortcut(.defaultAction)
                }
            } else {
                Text("This fan has no curve in this mode.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear {
            if !fans.contains(where: { $0.id == fan }), let first = fans.first { fan = first.id }
            if let p = ctl.policy { policy = p }
        }
        .task(id: "\(fan)-\(policy.rawValue)") { load() }
    }

    private func load() {
        curve = ctl.fanCurve(fan: fan, policy: policy)
    }
}

private struct FanCurveChart: View {
    @Binding var curve: FanCurve
    @State private var dragged: Int?

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    for pct in stride(from: 0, through: 100, by: 25) {
                        var line = Path()
                        let y = position(temp: tempRange.lowerBound, percent: pct, in: size).y
                        line.move(to: CGPoint(x: 0, y: y))
                        line.addLine(to: CGPoint(x: size.width, y: y))
                        ctx.stroke(line, with: .color(.secondary.opacity(0.2)), lineWidth: 0.5)
                    }
                    let points = curve.temps.indices.map {
                        position(temp: curve.temps[$0], percent: curve.percents[$0], in: size)
                    }
                    var path = Path()
                    path.addLines(points)
                    ctx.stroke(path, with: .color(.accentColor), lineWidth: 1.5)
                    for (i, p) in points.enumerated() {
                        let r: CGFloat = i == dragged ? 5 : 3.5
                        ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)),
                                 with: .color(.accentColor))
                    }
                }
                Text(readout)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { drag($0, in: size) }
                .onEnded { _ in dragged = nil })
        }
    }

    private var readout: String {
        guard let i = dragged else { return "fan % / °C" }
        return "\(curve.temps[i])°C  \(curve.percents[i])%"
    }

    private func position(temp: Int, percent: Int, in size: CGSize) -> CGPoint {
        let span = CGFloat(tempRange.upperBound - tempRange.lowerBound)
        return CGPoint(x: CGFloat(temp - tempRange.lowerBound) / span * size.width,
                       y: (1 - CGFloat(percent) / 100) * size.height)
    }

    private func drag(_ value: DragGesture.Value, in size: CGSize) {
        let i = dragged ?? nearest(to: value.startLocation, in: size)
        dragged = i
        let span = Double(tempRange.upperBound - tempRange.lowerBound)
        let temp = tempRange.lowerBound + Int((Double(value.location.x / size.width) * span).rounded())
        let pct = Int(((1 - Double(value.location.y / size.height)) * 100).rounded())

        // Stay between the neighbours, leaving each later point room to rise.
        let last = curve.temps.count - 1
        let lowTemp = i > 0 ? curve.temps[i - 1] + 1 : tempRange.lowerBound
        let highTemp = i < last ? curve.temps[i + 1] - 1 : tempRange.upperBound
        let lowPct = i > 0 ? curve.percents[i - 1] : percentRange.lowerBound
        let highPct = i < last ? curve.percents[i + 1] : percentRange.upperBound
        curve.temps[i] = min(max(temp, lowTemp), highTemp)
        curve.percents[i] = min(max(pct, lowPct), highPct)
        curve.isDefault = false
    }

    private func nearest(to point: CGPoint, in size: CGSize) -> Int {
        func distance(_ i: Int) -> CGFloat {
            let p = position(temp: curve.temps[i], percent: curve.percents[i], in: size)
            return hypot(p.x - point.x, p.y - point.y)
        }
        return curve.temps.indices.min { distance($0) < distance($1) } ?? 0
    }
}
