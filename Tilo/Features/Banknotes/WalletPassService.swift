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

enum WalletPassPreviewState: Equatable {
    case comingSoon
    case failed
}

enum WalletPassOutcome {
    case pass(PKPass)
    case preview
    case failed
}

enum WalletPassService {
    static let endpoint = URL(string: "https://tilotravel.app/api/wallet-pass")!

    static var canPresentAddPassesUI: Bool {
        PKAddPassesViewController.canAddPasses()
    }

    static func fetchPass(for request: WalletPassRequest) async -> WalletPassOutcome {
        guard canPresentAddPassesUI else {
            return .preview
        }

        var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)
        var items: [URLQueryItem] = [
            URLQueryItem(name: "from", value: request.fromCode),
            URLQueryItem(name: "to", value: request.toCode),
            URLQueryItem(name: "fromName", value: request.fromName),
            URLQueryItem(name: "toName", value: request.toName),
            URLQueryItem(name: "updated", value: BanknoteCatalog.iso8601String(from: request.updatedAt))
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
            return .failed
        }

        do {
            var urlRequest = URLRequest(url: url)
            urlRequest.httpMethod = "GET"
            urlRequest.setValue("application/vnd.apple.pkpass, application/json", forHTTPHeaderField: "Accept")
            urlRequest.timeoutInterval = 12

            let (data, response) = try await URLSession.shared.data(for: urlRequest)
            guard let http = response as? HTTPURLResponse else {
                return .failed
            }

            if http.statusCode == 501 {
                return .preview
            }

            guard (200...299).contains(http.statusCode) else {
                return .failed
            }

            let pass = try PKPass(data: data)
            return .pass(pass)
        } catch {
            return .failed
        }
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
