// SPDX-License-Identifier: GPL-2.0
// The Mouse tab: DPI slots, polling rate, angle snapping, lighting, battery,
// power-off, lift-off, debounce, buttons. Cards and rows in Buds Control's
// style (see PanelControls.swift); the panel header shows the mouse's name.
import SwiftUI

struct MouseView: View {
    @EnvironmentObject var mouse: MouseController
    @State private var dpiText = ["", "", "", ""]
    @State private var buttonsExpanded = false
    private let swatches: [Color] = [.white, .red, .orange, .yellow, .green, .cyan, .blue, .purple, .pink]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let model = mouse.model {
                if let st = mouse.state {
                    dpiSection(model, st)
                    sensorSection(model, st)
                    if st.battery != nil || st.powerOff != nil { powerSection(st) }
                    if model.hasRGB { lightSection(model, st) }
                    if let buttons = st.buttons { buttonSection(model, buttons) }
                } else {
                    ProgressView().controlSize(.small)
                }
                if let err = mouse.lastError {
                    Label(err, systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                Text("Settings are stored in the mouse.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: DPI

    private func dpiSection(_ model: MouseModel, _ st: MouseState) -> some View {
        Card(title: "DPI", symbol: "speedometer") {
            LiquidSegmented(items: Array(0..<model.dpiSlots), selection: st.dpiSlot - 1, height: 22,
                            onSelect: { mouse.setSlot($0 + 1) }, label: { slot, selected in
                segmentText("\(slot + 1)", selected: selected)
            }, fitToLabels: true)
            .disabled(!model.canChangeSlot)
            .opacity(model.canChangeSlot ? 1 : 0.5)
            .help(model.canChangeSlot ? "Use this DPI slot" : "Switch slots with the button on the mouse")
            HStack(spacing: 6) {
                ForEach(0..<model.dpiSlots, id: \.self) { i in
                    TextField("", text: Binding(
                        get: { dpiText[i].isEmpty ? "\(st.dpi[i])" : dpiText[i] },
                        set: { dpiText[i] = $0 }))
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.caption, design: .monospaced))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .onSubmit { commitDPI(model, i) }
                        .accessibilityLabel("DPI slot \(i + 1)")
                }
            }
            Text("\(model.minDPI)–\(model.maxDPI) in steps of \(model.dpiStep). Press Return to apply.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private func commitDPI(_ model: MouseModel, _ i: Int) {
        let text = dpiText[i]
        dpiText[i] = ""
        guard var v = Int(text.trimmingCharacters(in: .whitespaces)) else { return }
        v = min(max(v, max(model.minDPI, model.dpiStep)), model.maxDPI) / model.dpiStep * model.dpiStep
        mouse.setDPI(slot: i + 1, dpi: v)
    }

    // MARK: Sensor

    private func sensorSection(_ model: MouseModel, _ st: MouseState) -> some View {
        Card(title: "Sensor", symbol: "cpu") {
            LiquidSegmented(items: model.pollingRates, selection: st.pollingHz, height: 22,
                            onSelect: { mouse.setPolling($0) }, label: { hz, selected in
                segmentText(hz >= 1000 ? "\(hz / 1000)k Hz" : "\(hz)", selected: selected)
            }, fitToLabels: true)
            .accessibilityLabel("Polling rate")
            if model.angleSnapping {
                SwitchRow(title: "Angle snapping", symbol: "scope", isOn: Binding(
                    get: { st.angleSnapping },
                    set: { mouse.setAngleSnapping($0) }))
            }
            if let liftOff = st.liftOff {
                HStack {
                    Text("Lift-off").font(.caption)
                    Spacer(minLength: 4)
                    LiquidSegmented(items: [0, 1], selection: liftOff, height: 22,
                                    onSelect: { mouse.setLiftOff($0) }, label: { value, selected in
                        segmentText(value == 0 ? "Low" : "High", selected: selected)
                    }, fitToLabels: true)
                    .frame(width: 110)
                    .help("Changing this also resets the sensor's surface calibration")
                }
            }
            if let debounce = st.debounce {
                PickerRow(title: "Debounce",
                          value: mouseDebounceChoices.first { $0.code == debounce }?.title ?? "—",
                          options: mouseDebounceChoices.map { ($0.title, nil) }) { index in
                    mouse.setDebounce(mouseDebounceChoices[index].code)
                }
            }
        }
    }

    // MARK: Power

    private func powerSection(_ st: MouseState) -> some View {
        Card(title: "Power", symbol: "battery.100") {
            if let battery = st.battery {
                CompactLabel(symbol: st.charging ? "battery.100.bolt" : "battery.50",
                             value: "\(battery)%\(st.charging ? ", charging" : "")")
            }
            if let powerOff = st.powerOff {
                PickerRow(title: "Turn off after",
                          value: mousePowerOffChoices.first { $0.code == powerOff }?.title ?? "—",
                          options: mousePowerOffChoices.map { ($0.title, nil) }) { index in
                    mouse.setPowerOff(mousePowerOffChoices[index].code)
                }
            }
        }
    }

    // MARK: Buttons

    private func buttonSection(_ model: MouseModel, _ buttons: [UInt16]) -> some View {
        Card(title: "Buttons", symbol: "hand.tap") {
            Button {
                buttonsExpanded.toggle()
            } label: {
                HStack(spacing: 4) {
                    Text(buttonsExpanded ? "Hide buttons" : "Show buttons").font(.caption)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                        .rotationEffect(.degrees(buttonsExpanded ? 180 : 0))
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if buttonsExpanded {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(model.buttons.indices, id: \.self) { i in
                            let codes = buttonCodes(current: buttons[i])
                            PickerRow(title: model.buttons[i].name,
                                      value: MouseBinding.name(buttons[i]),
                                      options: codes.map { (MouseBinding.name($0), nil) }) { index in
                                mouse.setBinding(i, code: codes[index])
                            }
                        }
                    }
                }
                .frame(maxHeight: 220)
                HStack {
                    Spacer(minLength: 0)
                    Button("Reset all buttons") { mouse.resetBindings() }
                        .buttonStyle(AdaptiveGlassButtonStyle())
                        .controlSize(.small)
                }
                Text("Not every mouse has every button listed here.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func buttonCodes(current: UInt16) -> [UInt16] {
        var codes: [UInt16] = []
        if !MouseBinding.isKnown(current) { codes.append(current) }
        codes += MouseBinding.groups.flatMap { $0.items.map(\.code) }
        return codes
    }

    // MARK: Lighting

    private func lightSection(_ model: MouseModel, _ st: MouseState) -> some View {
        let light = mouse.currentLight()
        return Card(title: "Lighting", symbol: "lightbulb") {
            if model.zones.count > 1 {
                LiquidSegmented(items: [-1] + model.zones.indices, selection: mouse.zone ?? -1, height: 22,
                                onSelect: { mouse.setZone($0 < 0 ? nil : $0) }, label: { zone, selected in
                    segmentText(zone < 0 ? "All" : model.zones[zone].title, selected: selected)
                }, fitToLabels: true)
                .accessibilityLabel("Zone")
            }
            PickerRow(title: "Effect", value: light.mode.title,
                      options: model.modes.map { ($0.title, nil) }) { index in
                mouse.setMode(model.modes[index])
            }
            if light.mode != .off {
                HStack {
                    Image(systemName: "sun.min").foregroundStyle(.secondary)
                    BrightnessDragCatcher(value: light.brightness, max: model.maxBrightness) { mouse.setBrightness($0) }
                    Image(systemName: "sun.max").foregroundStyle(.secondary)
                }
            }
            if light.mode.usesColor {
                ChoiceRow(spacing: 5) {
                    ForEach(swatches.indices, id: \.self) { i in
                        ColorSwatch(color: swatches[i]) {
                            mouse.color = swatches[i]
                            mouse.sendColor()
                        }
                    }
                }
                HStack(alignment: .center, spacing: 12) {
                    ColorWheel(color: $mouse.color, onChange: { mouse.sendColor() })
                        .frame(width: 96, height: 96)
                    VStack(alignment: .leading, spacing: 8) {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(mouse.color)
                            .frame(width: 96, height: 30)
                            .overlay(RoundedRectangle(cornerRadius: 6)
                                .stroke(.secondary.opacity(0.4), lineWidth: 0.5))
                        HexField(color: $mouse.color, onChange: { mouse.sendColor() })
                    }
                }
            }
        }
    }
}

/// A slider that only sends when the drag ends (each change is a USB write + save).
private struct BrightnessDragCatcher: View {
    let value: Int
    let max: Int
    let commit: (Int) -> Void
    @State private var local: Double?

    var body: some View {
        Slider(value: Binding(
            get: { local ?? Double(value) },
            set: { local = $0 }), in: 0...Double(max), step: 1, onEditingChanged: { editing in
                if !editing, let v = local {
                    commit(Int(v.rounded()))
                    local = nil
                }
            })
    }
}
