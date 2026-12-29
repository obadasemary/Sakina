//
//  MarqueeTextView.swift
//  boringNotch
//
//  Created by Richard Kunkli on 08/08/2024.
//

import SakinaKit
import SwiftUI

struct SizePreferenceKey: PreferenceKey {
    static var defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        value = nextValue()
    }
}

struct MeasureSizeModifier: ViewModifier {
    func body(content: Content) -> some View {
        content.background(GeometryReader { geometry in
            Color.clear.preference(key: SizePreferenceKey.self, value: geometry.size)
        })
    }
}

struct MarqueeText: View {
    private static let gap: CGFloat = 20

    @Binding var text: String
    let font: Font
    let nsFont: NSFont.TextStyle
    let textColor: Color
    let backgroundColor: Color
    let minDuration: Double
    let frameWidth: CGFloat
    
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var textSize: CGSize = .zero
    
    init(_ text: Binding<String>, font: Font = .body, nsFont: NSFont.TextStyle = .body, textColor: Color = .primary, backgroundColor: Color = .clear, minDuration: Double = 3.0, frameWidth: CGFloat = 200) {
        _text = text
        self.font = font
        self.nsFont = nsFont
        self.textColor = textColor
        self.backgroundColor = backgroundColor
        self.minDuration = minDuration
        self.frameWidth = frameWidth
    }
    
    private var needsScrolling: Bool {
        textSize.width > frameWidth
    }
    
    private var textDirection: LayoutDirection {
        switch TextDirection.firstStrong(in: text) {
        case .leftToRight: .leftToRight
        case .rightToLeft: .rightToLeft
        case nil: layoutDirection
        }
    }

    var body: some View {
        Group {
            if reduceMotion {
                stillText
            } else {
                scrollingText
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityHidden(text.isEmpty)
    }

    private var stillText: some View {
        GeometryReader { _ in
            Text(text)
                .font(font)
                .foregroundColor(textColor)
                .lineLimit(1)
                .truncationMode(.tail)
                .background(backgroundColor)
                .frame(width: frameWidth, alignment: .leading)
                .background {
                    Text(text)
                        .font(font)
                        .fixedSize()
                        .hidden()
                        .modifier(MeasureSizeModifier())
                }
                .onPreferenceChange(SizePreferenceKey.self) { size in
                    textSize = CGSize(width: size.width, height: NSFont.preferredFont(forTextStyle: nsFont).pointSize)
                }
        }
        .environment(\.layoutDirection, needsScrolling ? textDirection : layoutDirection)
        .frame(height: textSize.height * 1.3)
    }

    private var scrollingText: some View {
        GeometryReader { _ in
            Group {
                if needsScrolling {
                    ScrollingStrip(
                        content: HStack(spacing: Self.gap) {
                            label
                            label.accessibilityHidden(true)
                        },
                        motion: StripMotion(
                            text: text, distance: textSize.width + Self.gap, speed: 30, pause: minDuration,
                            movesRight: textDirection == .rightToLeft
                        )
                    )
                    .background(backgroundColor)
                } else {
                    label
                        .fixedSize()
                        .background(backgroundColor)
                }
            }
            .frame(width: frameWidth, alignment: .leading)
            .background { measure }
            .clipped()
        }
        .environment(\.layoutDirection, needsScrolling ? textDirection : layoutDirection)
        .frame(height: textSize.height * 1.3)
    }

    private var label: some View {
        Text(text)
            .font(font)
            .foregroundColor(textColor)
    }

    private var measure: some View {
        Text(text)
            .font(font)
            .fixedSize()
            .hidden()
            .modifier(MeasureSizeModifier())
            .onPreferenceChange(SizePreferenceKey.self) { size in
                textSize = CGSize(width: size.width, height: NSFont.preferredFont(forTextStyle: nsFont).pointSize)
            }
    }
}
