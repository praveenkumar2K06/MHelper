// SPDX-License-Identifier: GPL-2.0
// Popover controls in Buds Control's style: compact cards, segmented pills,
// switch rows and menu rows. Written for MHelper's 256 pt native popup.
import SwiftUI

/// A rounded card, optionally headed by a symbol and a short title.
struct Card<Content: View>: View {
    var title: String?
    var symbol: String?
    @ViewBuilder var content: () -> Content

    init(title: String? = nil, symbol: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.symbol = symbol
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                HStack(spacing: 5) {
                    if let symbol {
                        Image(systemName: symbol)
                            .font(.system(size: 10, weight: .semibold))
                    }
                    Text(title)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                }
            }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .roundedRectGlass(cornerRadius: 14)
    }
}

/// Text inside a segmented control: only the chosen segment is emphasized.
func segmentText(_ title: String, selected: Bool) -> some View {
    Text(title)
        .font(.caption2.weight(selected ? .semibold : .medium))
        .foregroundStyle(selected ? Color.primary : Color.secondary)
        .lineLimit(1)
}

/// A row of choices, sized to its labels (fitToLabels) or spread evenly.
/// With `widthFor`, the caller can make selected segments flexible (nil width).
struct LiquidSegmented<Item: Hashable, Label: View>: View {
    let items: [Item]
    let selection: Item?
    let height: CGFloat
    let onSelect: (Item) -> Void
    let label: (Item, Bool) -> Label
    let fitToLabels: Bool
    let widthFor: ((Item, Bool) -> CGFloat?)?

    init(items: [Item], selection: Item, height: CGFloat = 28,
         onSelect: @escaping (Item) -> Void,
         @ViewBuilder label: @escaping (Item, Bool) -> Label,
         fitToLabels: Bool = false) {
        self.items = items
        self.selection = selection
        self.height = height
        self.onSelect = onSelect
        self.label = label
        self.fitToLabels = fitToLabels
        self.widthFor = nil
    }

    init(items: [Item], selection: Item?,
         onSelect: @escaping (Item) -> Void,
         @ViewBuilder label: @escaping (Item, Bool) -> Label,
         widthFor: @escaping (Item, Bool) -> CGFloat?) {
        self.items = items
        self.selection = selection
        self.height = 30
        self.onSelect = onSelect
        self.label = label
        self.fitToLabels = false
        self.widthFor = widthFor
    }

    @ViewBuilder var body: some View {
        if let widthFor {
            flexibleRow(widthFor: widthFor)
        } else {
            uniformRow
        }
    }

    private var uniformRow: some View {
        HStack(spacing: 2) {
            ForEach(items, id: \.self) { item in
                let selected = selection == item
                Button { onSelect(item) } label: {
                    label(item, selected)
                        .frame(maxWidth: fitToLabels ? nil : .infinity, minHeight: height - 4)
                        .padding(.horizontal, fitToLabels ? 8 : 4)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .background {
                    if selected { segmentBackground }
                }
                .frame(maxWidth: fitToLabels ? nil : .infinity)
            }
        }
        .padding(2)
        .frame(maxWidth: fitToLabels ? nil : .infinity)
        .fixedSize(horizontal: fitToLabels, vertical: true)
        .segmentTrack()
        .animation(.snappy(duration: 0.22), value: selection)
    }

    private func flexibleRow(widthFor: @escaping (Item, Bool) -> CGFloat?) -> some View {
        HStack(spacing: 2) {
            ForEach(items, id: \.self) { item in
                let selected = selection == item
                let width = widthFor(item, selected)
                Button { onSelect(item) } label: {
                    label(item, selected)
                        .frame(maxWidth: width == nil ? .infinity : nil, minHeight: height - 4)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(width: width)
                .background {
                    if selected { segmentBackground }
                }
            }
        }
        .padding(2)
        .segmentTrack()
        .animation(.snappy(duration: 0.22), value: selection)
    }

    private var segmentBackground: some View {
        RoundedRectangle(cornerRadius: 9)
            .fill(GlassSetting.solid ? Color(nsColor: .selectedControlColor)
                                    : Color.primary.opacity(0.12))
            .overlay(RoundedRectangle(cornerRadius: 9)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
    }
}

extension View {
    /// The track around a segmented control.
    @ViewBuilder func segmentTrack() -> some View {
        if GlassSetting.solid {
            self.background(RoundedRectangle(cornerRadius: 11)
                .fill(Color(nsColor: .controlBackgroundColor)))
                .overlay(RoundedRectangle(cornerRadius: 11)
                    .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
        } else {
            #if compiler(>=6.2)
            if #available(macOS 26.0, *) {
                self.glassEffect(.regular.interactive(), in: .rect(cornerRadius: 11))
            } else {
                plainSegmentTrack
            }
            #else
            plainSegmentTrack
            #endif
        }
    }

    private var plainSegmentTrack: some View {
        background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
    }
}

/// The ring glyph in the panel header.
struct StatusRing: View {
    let symbol: String
    let size: CGFloat

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.42, weight: .semibold))
            .frame(width: size, height: size)
            .circleGlass()
            .overlay(Circle().strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
    }
}

/// A labelled toggle row with a small symbol and an optional second line.
struct SwitchRow: View {
    let title: String
    var subtitle: String?
    let symbol: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 14)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.caption).lineLimit(1)
                if let subtitle {
                    Text(subtitle).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            Toggle(isOn: $isOn) { }
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
                .allowsHitTesting(false)
        }
        .contentShape(Rectangle())
        .onTapGesture { isOn.toggle() }
    }
}

/// A row that picks one value from a menu.
struct PickerRow: View {
    let title: String
    let value: String
    let options: [(String, String?)]
    let onSelect: (Int) -> Void

    var body: some View {
        HStack(spacing: 6) {
            Text(title).font(.caption).lineLimit(1)
            Spacer(minLength: 4)
            Menu {
                ForEach(options.indices, id: \.self) { i in
                    Button {
                        onSelect(i)
                    } label: {
                        if let symbol = options[i].1 {
                            Label(options[i].0, systemImage: symbol)
                        } else {
                            Text(options[i].0)
                        }
                    }
                }
            } label: {
                HStack(spacing: 3) {
                    Text(value).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
        }
    }
}

/// A compact symbol and value on one line.
struct CompactLabel: View {
    let symbol: String
    let value: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: symbol)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Text(value).font(.caption)
        }
    }
}
