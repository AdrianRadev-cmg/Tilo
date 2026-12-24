//
//  ScannerViewModel.swift
//  Tilo
//
//  Scanner state: live OCR prices, conversion, freeze, torch, and currency swap.
//

import AVFoundation
import Combine
import Foundation
import SwiftUI
import UIKit

struct ScannerAppliedAmount: Equatable {
    let amount: Double
    let sourceCode: String
    let sourceName: String
    let sourceFlag: String
    let targetCode: String
    let targetName: String
    let targetFlag: String
}

@MainActor
final class ScannerViewModel: ObservableObject {
    @Published var accessState: CameraAccessState = .notDetermined
    @Published var isFrozen = false
    @Published var isTorchOn = false
    @Published var isTorchAvailable = false
    @Published var detectedPrices: [ParsedPriceCandidate] = []
    @Published var selectedPriceID: String?
    @Published var convertedAmount: Double?
    @Published var isConverting = false
    @Published var frozenImage: UIImage?
    @Published var sourceCode: String
    @Published var sourceName: String
    @Published var sourceFlag: String
    @Published var targetCode: String
    @Published var targetName: String
    @Published var targetFlag: String
    @Published var selectionTick = 0

    let cameraService = CameraScannerService()

    private let exchangeService = ExchangeRateService.shared
    private var conversionTask: Task<Void, Never>?
    private var lastDetectionDate: Date?
    private let dropHoldInterval: TimeInterval = 0.5

    init(
        sourceCode: String,
        sourceName: String,
        sourceFlag: String,
        targetCode: String,
        targetName: String,
        targetFlag: String
    ) {
        self.sourceCode = sourceCode
        self.sourceName = sourceName
        self.sourceFlag = sourceFlag
        self.targetCode = targetCode
        self.targetName = targetName
        self.targetFlag = targetFlag

        cameraService.onObservations = { [weak self] observations in
            Task { @MainActor in
                self?.handleObservations(observations)
            }
        }
        cameraService.onFrozenImage = { [weak self] image in
            Task { @MainActor in
                guard let self else { return }
                self.frozenImage = image
                if self.isFrozen {
                    self.cameraService.stop()
                }
            }
        }
        cameraService.onTorchAvailabilityChanged = { [weak self] available in
            Task { @MainActor in
                self?.isTorchAvailable = available
            }
        }
        isTorchAvailable = CameraScannerService.defaultBackCameraHasTorch
    }

    var selectedPrice: ParsedPriceCandidate? {
        if let selectedPriceID {
            return detectedPrices.first { $0.id == selectedPriceID } ?? detectedPrices.first
        }
        return detectedPrices.first
    }

    var pairLabel: String {
        "\(sourceCode) → \(targetCode)"
    }

    func prepare() async {
        accessState = CameraScannerService.currentAccessState()

        if accessState == .notDetermined {
            accessState = await CameraScannerService.requestAccess()
        }

        if accessState == .authorised {
            isTorchAvailable = CameraScannerService.defaultBackCameraHasTorch
            if !isFrozen {
                cameraService.start()
            }
        }
    }

    func tearDown() {
        conversionTask?.cancel()
        cameraService.setTorch(false)
        cameraService.stop()
        isTorchOn = false
    }

    func toggleFreeze() {
        if isFrozen {
            isFrozen = false
            frozenImage = nil
            cameraService.start()
        } else {
            isFrozen = true
            cameraService.captureFreezeFrame()
        }
    }

    func toggleTorch() {
        guard isTorchAvailable else { return }
        isTorchOn.toggle()
        cameraService.setTorch(isTorchOn)
    }

    func swapCurrencies() {
        let code = sourceCode
        let name = sourceName
        let flag = sourceFlag
        sourceCode = targetCode
        sourceName = targetName
        sourceFlag = targetFlag
        targetCode = code
        targetName = name
        targetFlag = flag
        refreshConversion()
    }

    func selectPrice(_ price: ParsedPriceCandidate) {
        guard selectedPriceID != price.id else { return }
        selectedPriceID = price.id
        selectionTick += 1
        refreshConversion()
    }

    func appliedAmount() -> ScannerAppliedAmount? {
        guard let selectedPrice else { return nil }
        return ScannerAppliedAmount(
            amount: selectedPrice.amount,
            sourceCode: sourceCode,
            sourceName: sourceName,
            sourceFlag: sourceFlag,
            targetCode: targetCode,
            targetName: targetName,
            targetFlag: targetFlag
        )
    }

    func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    func formatSourceAmount(_ amount: Double) -> String {
        format(amount, currencyCode: sourceCode)
    }

    func formatTargetAmount(_ amount: Double) -> String {
        format(amount, currencyCode: targetCode)
    }

    // MARK: - Private

    private func handleObservations(_ observations: [PriceOCRObservation]) {
        guard !isFrozen else { return }

        let parsed = PriceTextParser.parse(observations: observations)
        let previousAmount = selectedPrice?.amount

        if parsed.isEmpty {
            if let lastDetectionDate,
               Date().timeIntervalSince(lastDetectionDate) < dropHoldInterval,
               !detectedPrices.isEmpty {
                return
            }

            detectedPrices = []
            selectedPriceID = nil
            if previousAmount != nil {
                refreshConversion()
            }
            return
        }

        lastDetectionDate = Date()
        detectedPrices = parsed

        if let previousAmount, let match = parsed.first(where: { abs($0.amount - previousAmount) < 0.0001 }) {
            selectedPriceID = match.id
        } else {
            selectedPriceID = parsed.first?.id
        }

        let newAmount = selectedPrice?.amount
        let amountChanged: Bool = {
            switch (previousAmount, newAmount) {
            case (nil, nil):
                return false
            case (nil, _), (_, nil):
                return true
            case let (old?, new?):
                return abs(new - old) >= 0.0001
            }
        }()

        if amountChanged {
            if newAmount != nil {
                selectionTick += 1
            }
            refreshConversion()
        }
    }

    private func refreshConversion() {
        conversionTask?.cancel()
        guard let amount = selectedPrice?.amount else {
            convertedAmount = nil
            isConverting = false
            return
        }

        isConverting = true
        conversionTask = Task { [weak self] in
            guard let self else { return }
            let converted = await self.exchangeService.convert(
                amount: amount,
                from: self.sourceCode,
                to: self.targetCode
            )
            guard !Task.isCancelled else { return }
            self.convertedAmount = converted
            self.isConverting = false
        }
    }

    private func format(_ amount: Double, currencyCode: String) -> String {
        let formatter = Self.zeroDecimalCurrencies.contains(currencyCode)
            ? Self.integerFormatter
            : Self.decimalFormatter
        return formatter.string(from: NSNumber(value: amount)) ?? String(format: "%.2f", amount)
    }

    private static let integerFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 0
        return formatter
    }()

    private static let decimalFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter
    }()

    private static let zeroDecimalCurrencies: Set<String> = [
        "JPY", "KRW", "VND", "IDR", "CLP", "ISK", "HUF", "TWD", "UGX", "RWF",
        "XAF", "XOF", "XPF", "KMF", "DJF", "GNF", "PYG", "VUV", "BIF"
    ]
}
