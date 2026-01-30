//
//  PairingView.swift
//  AgentX
//
//  Enter 6-digit pairing code and connect to gateway.
//

import SwiftUI

struct PairingView: View {
    @StateObject private var viewModel = PairingViewModel()

    var body: some View {
        NavigationStack {
            Form {
                Section("Gateway") {
                    TextField("Host", text: $viewModel.gatewayHost)
                        .textContentType(.URL)
                        .autocapitalization(.none)
                    TextField("Port", text: $viewModel.gatewayPort)
                        .keyboardType(.numberPad)
                }
                Section("Pairing Code") {
                    TextField("6-digit code", text: $viewModel.pairingCode)
                        .keyboardType(.numberPad)
                }
                if let error = viewModel.errorMessage {
                    Section {
                        Text(error).foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Pair Device")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Pair") { Task { await viewModel.pair() } }
                        .disabled(viewModel.isPairing || !viewModel.canPair)
                }
            }
            .overlay {
                if viewModel.isPairing {
                    ProgressView("Pairing…").padding()
                }
            }
        }
    }
}

#Preview {
    PairingView()
}
