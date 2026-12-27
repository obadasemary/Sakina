//
//  TabButton.swift
//  boringNotch
//
//  Created by Hugo Persson on 2024-08-24.
//

import SwiftUI

struct TabButton: View {
    let label: LocalizedStringKey
    let icon: String
    let selected: Bool
    var showsName = false
    let onClick: () -> Void
    
    var body: some View {
        Button(action: onClick) {
            if showsName {
                HStack(spacing: 6) {
                    Image(systemName: icon)
                    Text(label)
                        .font(.system(size: 12))
                        .lineLimit(1)
                }
                .padding(.horizontal, 10)
                .frame(maxHeight: .infinity)
                .fixedSize(horizontal: true, vertical: false)
                .contentShape(Capsule())
            } else {
                Image(systemName: icon)
                    .frame(maxWidth: 34)
                    .contentShape(Capsule())
            }
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

#Preview {
    TabButton(label: "Home", icon: "tray.fill", selected: true) {
        print("Tapped")
    }
}
