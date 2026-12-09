// SPDX-License-Identifier: GPL-2.0
// Liquid Glass compat, in Buds Control's style (MIT License,
// Copyright (c) 2026 amarsakore -- see PanelControls.swift).
//
// The panel itself is a MenuBarExtra window: the system supplies its Regular
// glass background, exactly as in Buds Control, so only small extras (circle
// buttons, the not-loaded card) carry glass of their own. The panel falls
// back to plain fills/materials before macOS 26, and to bordered buttons.
import SwiftUI

/// "Solid panels" in the app: plain backgrounds and buttons, no Liquid Glass.
/// Set from Controller.solidPanels before any panel is built.
enum GlassSetting {
    static var solid = false
}

extension View {
    /// Glass shapes only blend when they touch; spacing 0 keeps them from
    /// picking up each other's lens (Buds Control wraps its whole popover).
    @ViewBuilder func panelGlassContainer() -> some View {
        #if compiler(>=6.2)
        if !GlassSetting.solid, #available(macOS 26.0, *) {
            SwiftUICore.GlassEffectContainer(spacing: 0) { self }
        } else {
            self
        }
        #else
        self
        #endif
    }

    @ViewBuilder
    func circleGlass(interactive: Bool = false) -> some View {
        if GlassSetting.solid {
            self.background(Circle().fill(Color(nsColor: .controlBackgroundColor)))
                .overlay(Circle().strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
        } else {
            #if compiler(>=6.2)
            if #available(macOS 26.0, *) {
                if interactive {
                    self.glassEffect(.regular.interactive(), in: .circle)
                } else {
                    self.glassEffect(.regular, in: .circle)
                }
            } else {
                plainCircleGlass
            }
            #else
            plainCircleGlass
            #endif
        }
    }

    private var plainCircleGlass: some View {
        background(Circle().fill(Color.primary.opacity(0.08)))
            .overlay(Circle().strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
    }

    @ViewBuilder
    func roundedRectGlass(cornerRadius: CGFloat) -> some View {
        if GlassSetting.solid {
            self.background(RoundedRectangle(cornerRadius: cornerRadius)
                .fill(Color(nsColor: .controlBackgroundColor)))
                .overlay(RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
        } else {
            #if compiler(>=6.2)
            if #available(macOS 26.0, *) {
                self.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
            } else {
                plainRoundedRectGlass(cornerRadius: cornerRadius)
            }
            #else
            plainRoundedRectGlass(cornerRadius: cornerRadius)
            #endif
        }
    }

    private func plainRoundedRectGlass(cornerRadius: CGFloat) -> some View {
        background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
    }
}

/// The system's glass button (macOS 26); a bordered button before it or in Solid panels.
struct AdaptiveGlassButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        #if compiler(>=6.2)
        if !GlassSetting.solid, #available(macOS 26.0, *) {
            Button(configuration).buttonStyle(SwiftUI.GlassButtonStyle())
        } else {
            Button(configuration).buttonStyle(.bordered)
        }
        #else
        Button(configuration).buttonStyle(.bordered)
        #endif
    }
}

struct AdaptiveGlassProminentButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        #if compiler(>=6.2)
        if !GlassSetting.solid, #available(macOS 26.0, *) {
            Button(configuration).buttonStyle(SwiftUI.GlassProminentButtonStyle())
        } else {
            Button(configuration).buttonStyle(.borderedProminent)
        }
        #else
        Button(configuration).buttonStyle(.borderedProminent)
        #endif
    }
}

extension PrimitiveButtonStyle where Self == AdaptiveGlassButtonStyle {
    static var glass: AdaptiveGlassButtonStyle { AdaptiveGlassButtonStyle() }
}

extension PrimitiveButtonStyle where Self == AdaptiveGlassProminentButtonStyle {
    static var glassProminent: AdaptiveGlassProminentButtonStyle { AdaptiveGlassProminentButtonStyle() }
}

/// A row of colour swatches. The row itself is plain.
struct ChoiceRow<Content: View>: View {
    var spacing: CGFloat = 6
    @ViewBuilder var content: () -> Content

    var body: some View {
        HStack(spacing: spacing, content: content)
    }
}

/// One colour to tap. Solid, with a thin ring: glass over it would tint the
/// colour and make a row of swatches look like glass blobs.
struct ColorSwatch: View {
    let color: Color
    let action: () -> Void

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 18, height: 18)
            .overlay(Circle().stroke(.secondary.opacity(0.5), lineWidth: 0.5))
            .onTapGesture(perform: action)
    }
}
