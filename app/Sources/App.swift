// SPDX-License-Identifier: GPL-2.0
// MHelper: menu-bar app for MHelper.kext. The panel is a MenuBarExtra window
// styled like Buds Control's: the system supplies the glass background, and
// the content is a compact header, liquid segmented controls and cards.
import SwiftUI

@main
struct MHelperApp: App {
    @StateObject private var ctl = Controller()
    @StateObject private var mouse = MouseController()

    var body: some Scene {
        MenuBarExtra {
            PanelView()
                .environmentObject(ctl)
                .environmentObject(mouse)
        } label: {
            Image(systemName: (ctl.policy ?? .balanced).symbol)
                .font(.system(size: 15, weight: .medium))
        }
        .menuBarExtraStyle(.window)
    }
}

struct PanelView: View {
    @EnvironmentObject var ctl: Controller
    @EnvironmentObject var mouse: MouseController
    @State private var tab = 0
    private let swatches: [Color] = [.white, .red, .orange, .yellow, .green, .cyan, .blue, .purple, .pink]

    var body: some View {
        // Spacing 0: glass shapes only blend when they touch, so nothing nearby picks up the lens.
        VStack(spacing: 10) {
                header
                if mouse.model != nil { tabs }
                if showingMouse {
                    MouseView()
                } else if ctl.status == nil {
                    notLoaded
                    if ctl.hasRGB || ctl.hasBrightness { keyboardSection }
                } else {
                    if ctl.features.contains(.thermal) { modeSection }
                    if !ctl.features.intersection([.cpuFan, .gpuFan, .midFan]).isEmpty { fanSection }
                    if ctl.hasBrightness || ctl.hasRGB { keyboardSection }
                    if let err = ctl.lastError {
                        Label(err, systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                    VStack(spacing: 8) {
                        if ctl.features.contains(.chargeLimit) { batterySection }
                        if !ctl.features.intersection([.cpuFanCurve, .gpuFanCurve, .midFanCurve]).isEmpty {
                            FanCurveSection()
                        }
                        if ctl.features.contains(.panelOD) || ctl.features.contains(.dgpu)
                            || ctl.features.contains(.optimalBrightness) { displaySection }
                        if ctl.features.contains(.fnLock) || ctl.features.contains(.bootSound) { systemSection }
                    }
                }
        }
        .panelGlassContainer()
        .padding(12)
        .frame(width: 256)
        .animation(.spring(response: 0.42, dampingFraction: 0.74), value: ctl.policy)
        .animation(.snappy(duration: 0.22), value: tab)
        .onAppear { ctl.startPolling() }
        .onDisappear { ctl.stopPolling() }
    }

    private var showingMouse: Bool { mouse.model != nil && tab == 1 }

    // MARK: Header (Buds Control's: ring glyph, name + status, round glass buttons)

    private var header: some View {
        HStack(spacing: 10) {
            StatusRing(symbol: headerSymbol, size: 34)
            VStack(alignment: .leading, spacing: 0) {
                Text(headerTitle).font(.subheadline.weight(.semibold)).lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(headerSubtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            Spacer(minLength: 0)
            menu
        }
    }

    private var headerSymbol: String {
        if showingMouse { return "computermouse" }
        if ctl.status == nil { return "bolt.slash" }
        return (ctl.policy ?? .balanced).symbol
    }

    private var headerTitle: String {
        showingMouse ? (mouse.model?.name ?? "Mouse") : "MHelper"
    }

    private var headerSubtitle: String {
        if showingMouse {
            if let battery = mouse.state?.battery {
                return "\(battery)%\(mouse.state?.charging == true ? " · Charging" : "")"
            }
            return mouse.state == nil ? "Reading…" : "Connected"
        }
        guard ctl.status != nil else { return "Driver not loaded" }
        var status = (ctl.policy ?? .balanced).title
        if let rpm = ctl.status?.cpuFanRPM ?? ctl.status?.gpuFanRPM ?? ctl.status?.midFanRPM {
            status += " · \(rpm) rpm"
        }
        return status
    }

    private var menu: some View {
        Menu {
            Button("Refresh") {
                if showingMouse { mouse.refresh() } else { ctl.refresh() }
            }
            .keyboardShortcut("r")
            Toggle("Open at Login", isOn: $ctl.launchAtLogin)
            Toggle("Solid panels (no Liquid Glass)", isOn: $ctl.solidPanels)
            Divider()
            Button("Quit MHelper") { NSApp.terminate(nil) }.keyboardShortcut("q")
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 24, height: 24)
                .circleGlass(interactive: true)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .fixedSize()
    }

    private var tabs: some View {
        LiquidSegmented(items: [0, 1], selection: tab, height: 22,
                        onSelect: { tab = $0 }, label: { item, selected in
            HStack(spacing: 4) {
                Image(systemName: item == 0 ? "laptopcomputer" : "computermouse")
                    .font(.system(size: 11, weight: .semibold))
                Text(item == 0 ? "Laptop" : "Mouse")
                    .font(.caption2.weight(selected ? .semibold : .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(selected ? Color.primary : Color.secondary)
        }, fitToLabels: true)
        .help("Laptop or mouse controls")
    }

    private func confirmEco() {
        let alert = NSAlert()
        alert.messageText = "Turn off the NVIDIA GPU?"
        alert.informativeText = "The dGPU stays powered off, in Windows too, until you turn Eco mode off again. A reboot may be needed for it to come back."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Turn off").hasDestructiveAction = true
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn { ctl.setEco(true) }
    }

    /// Buds Control's disconnected card.
    private var notLoaded: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Driver not loaded", systemImage: "bolt.slash")
                .font(.caption.weight(.semibold))
            Text(ctl.lastError ?? "MHelper.kext is not running.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("Put MHelper.kext in EFI/OC/Kexts, add it to config.plist and reboot. See \"How to install.txt\".")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer(minLength: 0)
                Button("Retry") { ctl.refresh(); ctl.applySaved() }
                    .buttonStyle(AdaptiveGlassButtonStyle())
                    .controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .roundedRectGlass(cornerRadius: 14)
    }

    // MARK: Performance

    private var modeSection: some View {
        LiquidSegmented(items: Policy.uiOrder, selection: ctl.policy,
                        onSelect: { ctl.setPolicy($0) }) { p, selected in
            HStack(spacing: 5) {
                policySymbol(p, selected: selected)
                if selected {
                    Text(p.title)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .fixedSize()
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
            .foregroundStyle(selected ? Color.primary : Color.secondary)
            .help(p.title)
            .accessibilityLabel(p.title)
        } widthFor: { _, selected in selected ? nil : 40 }
    }

    @ViewBuilder private func policySymbol(_ p: Policy, selected: Bool) -> some View {
        if #available(macOS 14.0, *) {
            Image(systemName: p.symbol)
                .font(.system(size: 12, weight: .semibold))
                .symbolEffect(.bounce, value: selected)
        } else {
            Image(systemName: p.symbol)
                .font(.system(size: 12, weight: .semibold))
        }
    }

    // MARK: Fans

    private var fanSection: some View {
        HStack(spacing: 0) {
            if ctl.features.contains(.cpuFan) {
                fanTile("CPU fan", ctl.status?.cpuFanRPM)
                Spacer(minLength: 0)
            }
            if ctl.features.contains(.gpuFan) {
                fanTile("GPU fan", ctl.status?.gpuFanRPM)
                Spacer(minLength: 0)
            }
            if ctl.features.contains(.midFan) {
                fanTile("Mid fan", ctl.status?.midFanRPM)
            }
        }
        .padding(.horizontal, 6)
    }

    private func fanTile(_ title: String, _ rpm: UInt32?) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(rpm.map { "\($0) rpm" } ?? "–")
                .font(.caption.monospacedDigit())
        }
    }

    // MARK: Keyboard

    private var keyboardSection: some View {
        Card(title: "Keyboard", symbol: "keyboard") {
            if ctl.hasBrightness {
                LiquidSegmented(items: [0, 1, 2, 3],
                                selection: ctl.kbdLevel ?? Int(ctl.status?.kbdLevel ?? 0),
                                height: 22,
                                onSelect: { ctl.setKbd($0) }, label: { level, selected in
                    segmentText(["Off", "Low", "Mid", "High"][level], selected: selected)
                }, fitToLabels: true)
                .accessibilityLabel("Brightness")
            }
            if let error = ctl.auraError {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            if ctl.hasRGB {
                ChoiceRow(spacing: 5) {
                    ForEach(swatches.indices, id: \.self) { i in
                        ColorSwatch(color: swatches[i]) {
                            ctl.color = swatches[i]
                            ctl.sendColor()
                        }
                    }
                    ColorPicker("", selection: Binding(
                        get: { ctl.color },
                        set: { ctl.color = $0; ctl.sendColor() }), supportsOpacity: false)
                        .labelsHidden()
                        .help("System colour picker")
                }
                HStack(alignment: .center, spacing: 12) {
                    ColorWheel(color: $ctl.color, onChange: { ctl.sendColor() })
                        .frame(width: 100, height: 100)
                    VStack(alignment: .leading, spacing: 8) {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(ctl.color)
                            .frame(width: 96, height: 30)
                            .overlay(RoundedRectangle(cornerRadius: 6)
                                .stroke(.secondary.opacity(0.4), lineWidth: 0.5))
                        HexField(color: $ctl.color, onChange: { ctl.sendColor() })
                        let (r, g, b) = ctl.color.rgb255
                        Text("R \(r)  G \(g)  B \(b)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                PickerRow(title: "Effect", value: ctl.effect.title,
                          options: Effect.allCases.map { ($0.title, nil) }) { index in
                    ctl.effect = Effect.allCases[index]
                    ctl.sendColor()
                }
                if ctl.effect != .staticColor {
                    PickerRow(title: "Speed", value: ["Slow", "Medium", "Fast"][min(max(ctl.speed, 0), 2)],
                              options: [("Slow", nil), ("Medium", nil), ("Fast", nil)]) { index in
                        ctl.speed = index
                        ctl.sendColor()
                    }
                }
                if ctl.features.contains(.rgbState) {
                    SwitchRow(title: "Lit while asleep", symbol: "moon.stars", isOn: Binding(
                        get: { ctl.lightsWhenAsleep },
                        set: { ctl.setLightsWhenAsleep($0) }))
                }
                if ctl.canSaveColor {
                    HStack {
                        Spacer(minLength: 0)
                        Button("Save to firmware") { ctl.saveColorToFirmware() }
                            .buttonStyle(AdaptiveGlassButtonStyle())
                            .controlSize(.small)
                            .help("Keep this colour after reboot, also in Windows")
                    }
                }
            }
        }
    }

    // MARK: Battery, fan curves, display and system (always visible)

    private var batterySection: some View {
        Card(title: "Battery", symbol: "battery.75") {
            LiquidSegmented(items: [60, 80, 100], selection: ctl.chargeLimit ?? 100, height: 22,
                            onSelect: { ctl.setCharge($0) }, label: { limit, selected in
                segmentText("\(limit)%", selected: selected)
            }, fitToLabels: true)
            Text("Charge limit").font(.caption2).foregroundStyle(.secondary)
        }
    }

    private var systemSection: some View {
        Card(title: "System", symbol: "gearshape") {
            if ctl.features.contains(.fnLock) {
                SwitchRow(title: "Fn lock", symbol: "fn", isOn: Binding(
                    get: { ctl.status?.fnLock ?? ctl.fnLock ?? true },
                    set: { ctl.setFnLock($0) }))
            }
            if ctl.features.contains(.bootSound) {
                SwitchRow(title: "Boot sound", symbol: "speaker.wave.2", isOn: Binding(
                    get: { ctl.status?.bootSound ?? false },
                    set: { ctl.setBootSound($0) }))
            }
        }
    }

    private var displaySection: some View {
        Card(title: "Display & GPU", symbol: "display") {
            if ctl.features.contains(.optimalBrightness) {
                SwitchRow(title: "Optimal display brightness", symbol: "sun.max",
                          isOn: Binding(
                    get: { ctl.status?.optimalBrightness ?? ctl.optimalBrightness ?? false },
                    set: { ctl.setOptimalBrightness($0) }))
                    .help("ASUS changes the backlight with the picture. Off keeps it steady. MHelper re-applies your choice at launch.")
            }
            if ctl.features.contains(.panelOD) {
                SwitchRow(title: "Panel overdrive", symbol: "gauge", isOn: Binding(
                    get: { ctl.status?.panelOD ?? false },
                    set: { ctl.setPanelOD($0) }))
            }
            if ctl.features.contains(.dgpu) {
                SwitchRow(title: "Eco mode", subtitle: "NVIDIA GPU off", symbol: "leaf", isOn: Binding(
                    get: { ctl.status?.dgpuDisabled ?? false },
                    set: { on in if on { confirmEco() } else { ctl.setEco(false) } }))
                .disabled(ctl.status?.gpuMuxHybrid == false || ctl.ecoBusy)
                if ctl.status?.gpuMuxHybrid == false {
                    Text("The GPU MUX is in dGPU-only mode; switch it back in Windows first.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
