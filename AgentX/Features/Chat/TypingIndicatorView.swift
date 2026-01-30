//
//  TypingIndicatorView.swift
//  AgentX
//

import SwiftUI

struct TypingIndicatorView: View {
    var body: some View {
        HStack {
            Text("…")
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.gray.opacity(0.2))
                .clipShape(RoundedRectangle(cornerRadius: 16))
            Spacer(minLength: 48)
        }
    }
}
