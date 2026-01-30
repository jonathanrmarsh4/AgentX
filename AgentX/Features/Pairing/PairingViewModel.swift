//
//  PairingViewModel.swift
//  AgentX
//

import Foundation

@MainActor
final class PairingViewModel: ObservableObject {
    @Published var gatewayHost = ""
    @Published var gatewayPort = "18789"
    @Published var pairingCode = ""
    @Published var isPairing = false
    @Published var errorMessage: String?

    var canPair: Bool {
        !gatewayHost.isEmpty && !pairingCode.isEmpty && pairingCode.count == 6
    }

    func pair() async {
        guard canPair else { return }
        isPairing = true
        errorMessage = nil
        defer { isPairing = false }

        _ = await PushNotificationService.shared.requestAuthorization()
        let pushToken = await MainActor.run { PushNotificationService.shared.deviceToken }

        do {
            try await APIClient.shared.pair(
                gatewayHost: gatewayHost.trimmingCharacters(in: .whitespacesAndNewlines),
                port: gatewayPort.isEmpty ? "18789" : gatewayPort,
                pairingCode: pairingCode.trimmingCharacters(in: .whitespacesAndNewlines),
                pushToken: pushToken
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
