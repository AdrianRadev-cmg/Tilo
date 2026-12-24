//
//  WalletPassService.swift
//  Tilo
//
//  Downloads a Tilo Quick Cheat-Sheet pass and presents Apple Wallet when signing is configured.
//

import Foundation
import PassKit
import SwiftUI
import UIKit

struct WalletPassRequest: Equatable {
    let fromCode: String
    let fromName: String
    let toCode: String
    let toName: String
    let rate: Double?
    let updatedAt: Date
    let denominations: [Double]
}

enum WalletPassOutcome {
    case pass(PKPass)
    case preview(reason: String)
    case failed(String)
}

enum WalletPassService {
    static let endpoint = URL(string: "https://tilotravel.app/api/wallet-pass")!
    static let unconfiguredReason = "Apple Pass Type ID certificate not yet configured"

    static var canPresentAddPassesUI: Bool {
        PKAddPassesViewController.canAddPasses()
    }

    static func fetchPass(for request: WalletPassRequest) async -> WalletPassOutcome {
        guard canPresentAddPassesUI else {
            return .preview(reason: unconfiguredReason)
        }

        var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)
        var items: [URLQueryItem] = [
            URLQueryItem(name: "from", value: request.fromCode),
            URLQueryItem(name: "to", value: request.toCode),
            URLQueryItem(name: "fromName", value: request.fromName),
            URLQueryItem(name: "toName", value: request.toName),
            URLQueryItem(name: "updated", value: ISO8601DateFormatter().string(from: request.updatedAt))
        ]
        if let rate = request.rate, rate > 0 {
            items.append(URLQueryItem(name: "rate", value: String(rate)))
        }
        if !request.denominations.isEmpty {
            let joined = request.denominations.map { value in
                value.rounded() == value ? String(Int(value)) : String(value)
            }.joined(separator: ",")
            items.append(URLQueryItem(name: "denominations", value: joined))
        }
        components?.queryItems = items

        guard let url = components?.url else {
            return .failed("Unable to build the Wallet pass request.")
        }

        do {
            var urlRequest = URLRequest(url: url)
            urlRequest.httpMethod = "GET"
            urlRequest.setValue("application/vnd.apple.pkpass, application/json", forHTTPHeaderField: "Accept")
            urlRequest.timeoutInterval = 12

            let (data, response) = try await URLSession.shared.data(for: urlRequest)
            guard let http = response as? HTTPURLResponse else {
                return .preview(reason: unconfiguredReason)
            }

            if http.statusCode == 501 {
                return .preview(reason: decodeReason(from: data) ?? unconfiguredReason)
            }

            guard (200...299).contains(http.statusCode) else {
                return .preview(reason: unconfiguredReason)
            }

            let pass = try PKPass(data: data)
            return .pass(pass)
        } catch {
            return .preview(reason: unconfiguredReason)
        }
    }

    private static func decodeReason(from data: Data) -> String? {
        guard
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let reason = json["reason"] as? String,
            !reason.isEmpty
        else {
            return nil
        }
        return reason
    }
}

struct AddPassesView: UIViewControllerRepresentable {
    let pass: PKPass
    var onFinish: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onFinish: onFinish)
    }

    func makeUIViewController(context: Context) -> UIViewController {
        guard let controller = PKAddPassesViewController(pass: pass) else {
            return UIViewController()
        }
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        context.coordinator.onFinish = onFinish
    }

    final class Coordinator: NSObject, PKAddPassesViewControllerDelegate {
        var onFinish: () -> Void

        init(onFinish: @escaping () -> Void) {
            self.onFinish = onFinish
        }

        func addPassesViewControllerDidFinish(_ controller: PKAddPassesViewController) {
            onFinish()
        }
    }
}
