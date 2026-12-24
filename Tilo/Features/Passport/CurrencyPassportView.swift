//
//  CurrencyPassportView.swift
//  Tilo
//
//  Flighty-style Currency Passport: stats strip, collectible stamps, share.
//

import SwiftUI

struct CurrencyPassportView: View {
    var onOpenConvert: () -> Void
    var onConvertCurrency: (String) -> Void
    var onClose: () -> Void

    @State private var store = CurrencyPassportStore.shared
    @State private var newlyUnlockedCode: String?

    init(
        onOpenConvert: @escaping () -> Void,
        onConvertCurrency: @escaping (String) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.onOpenConvert = onOpenConvert
        self.onConvertCurrency = onConvertCurrency
        self.onClose = onClose
        _newlyUnlockedCode = State(initialValue: CurrencyPassportStore.shared.latestUnlock?.currencyCode)
    }
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var selectedYearFilter: String = "all"
    @State private var selectedStamp: CurrencyStamp?
    @State private var showShareSheet = false

    private var selectedYear: Int? {
        Int(selectedYearFilter)
    }

    private var visibleStamps: [CurrencyStamp] {
        store.stamps(inYear: selectedYear)
    }

    private var yearLabel: String {
        if let selectedYear {
            return String(selectedYear)
        }
        return String(Calendar(identifier: .gregorian).component(.year, from: Date()))
    }

    var body: some View {
        ZStack {
            CurrencyPassportCanvas.gradient
                .overlay(Color.black.opacity(0.30))
                .ignoresSafeArea()

            VStack(spacing: 16) {
                topBar
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        header
                        statsStrip
                        yearPicker
                        stampContent
                    }
                    .padding(.bottom, 16)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .preferredColorScheme(.dark)
        .environment(\.locale, Locale(identifier: "en_GB"))
        .accessibilityAddTraits(.isModal)
        .sheet(item: $selectedStamp) { stamp in
            CurrencyStampDetailSheet(
                stamp: stamp,
                onConvert: { code in
                    onConvertCurrency(code)
                    close()
                },
                onClose: { selectedStamp = nil }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .accessibilityAddTraits(.isModal)
        }
        .sheet(isPresented: $showShareSheet) {
            PassportShareSheet(
                stamps: visibleStamps,
                yearLabel: yearLabel,
                currencyCount: visibleStamps.count,
                regionCount: store.regionCount(inYear: selectedYear),
                onClose: { showShareSheet = false }
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .accessibilityAddTraits(.isModal)
        }
        .onAppear {
            if let code = store.latestUnlock?.currencyCode {
                newlyUnlockedCode = code
            }
            store.consumeLatestUnlock()
        }
    }

    // MARK: - Chrome

    private var topBar: some View {
        HStack(alignment: .center, spacing: 12) {
            Text("TILO PASSPORT · \(yearLabel)")
                .font(.system(size: 11, weight: .semibold))
                .tracking(1.1)
                .foregroundColor(.white.opacity(0.55))
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 8)

            GlassEffectContainer(spacing: 12) {
                HStack(spacing: 12) {
                    if !store.stamps.isEmpty {
                        glassIconButton(
                            systemName: "square.and.arrow.up",
                            label: "Share passport",
                            hint: "Double tap to preview and share your passport card"
                        ) {
                            showShareSheet = true
                        }
                    }

                    glassIconButton(
                        systemName: "xmark",
                        label: "Close passport",
                        hint: "Double tap to return to Settings"
                    ) {
                        close()
                    }
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Currency Passport")
                .font(.title.bold())
                .foregroundColor(.white)
                .accessibilityAddTraits(.isHeader)

            if let latest = store.latestStamp {
                Text(CurrencyPassportFormat.latestLine(code: latest.currencyCode, date: latest.lastConvertedAt))
                    .font(.subheadline.monospacedDigit())
                    .foregroundColor(.white.opacity(0.7))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var statsStrip: some View {
        let currencies = visibleStamps.count
        let regions = store.regionCount(inYear: selectedYear)
        let conversions = store.conversionCount(inYear: selectedYear)

        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 0) {
                    statColumn(value: currencies, label: "Currencies")
                    statsHairlineHorizontal
                    statColumn(value: regions, label: "Regions")
                    statsHairlineHorizontal
                    statColumn(value: conversions, label: "Conversions")
                }
            } else {
                HStack(spacing: 0) {
                    statColumn(value: currencies, label: "Currencies")
                    statsHairlineVertical
                    statColumn(value: regions, label: "Regions")
                    statsHairlineVertical
                    statColumn(value: conversions, label: "Conversions")
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 14)
        .background(
            Color.clear
                .glassEffect(in: .rect(cornerRadius: 16))
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(currencies) \(currencies == 1 ? "currency" : "currencies"), \(regions) \(regions == 1 ? "region" : "regions"), \(conversions) \(conversions == 1 ? "conversion" : "conversions")")
    }

    private func statColumn(value: Int, label: String) -> some View {
        VStack(spacing: 4) {
            Text("\(value)")
                .font(.title2.weight(.semibold).monospacedDigit())
                .foregroundColor(.white)
            Text(label)
                .font(.caption)
                .foregroundColor(.white.opacity(0.62))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 8 : 0)
    }

    private var statsHairlineVertical: some View {
        Rectangle()
            .fill(Color.white.opacity(0.10))
            .frame(width: 0.5, height: 32)
    }

    private var statsHairlineHorizontal: some View {
        Rectangle()
            .fill(Color.white.opacity(0.10))
            .frame(height: 0.5)
            .padding(.horizontal, 16)
    }

    @ViewBuilder
    private var yearPicker: some View {
        if store.spansMultipleYears {
            Picker("Year", selection: $selectedYearFilter) {
                Text("All").tag("all")
                ForEach(store.calendarYears, id: \.self) { year in
                    Text(String(year)).tag(String(year))
                }
            }
            .pickerStyle(.segmented)
            .accessibilityLabel("Passport year")
        }
    }

    @ViewBuilder
    private var stampContent: some View {
        if store.stamps.isEmpty {
            emptyState
        } else if visibleStamps.isEmpty {
            Text("No stamps in \(yearLabel)")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.6))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            stampGrid
                .padding(.bottom, 12)
        }
    }

    private var stampGrid: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 16) {
                    ForEach(visibleStamps) { stamp in
                        CurrencyStampCell(
                            stamp: stamp,
                            isNewlyUnlocked: stamp.currencyCode == newlyUnlockedCode
                        ) {
                            selectedStamp = stamp
                        }
                    }
                }
            } else {
                let columns = [
                    GridItem(.flexible(), spacing: 20),
                    GridItem(.flexible(), spacing: 20)
                ]
                LazyVGrid(columns: columns, spacing: 24) {
                    ForEach(visibleStamps) { stamp in
                        CurrencyStampCell(
                            stamp: stamp,
                            isNewlyUnlocked: stamp.currencyCode == newlyUnlockedCode
                        ) {
                            selectedStamp = stamp
                        }
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 20) {
            HStack(spacing: 16) {
                CurrencyStampView(currencyCode: "GBP", width: 92, presentation: .ghost, appliesTilt: false)
                CurrencyStampView(currencyCode: "EUR", width: 92, presentation: .ghost, appliesTilt: false)
                CurrencyStampView(currencyCode: "JPY", width: 92, presentation: .ghost, appliesTilt: false)
            }
            .accessibilityHidden(true)

            Text("Your passport is ready")
                .font(.title3.weight(.semibold))
                .foregroundColor(.white)

            Button {
                onOpenConvert()
                close()
            } label: {
                Text("Convert a currency")
                    .font(.body.weight(.semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 44)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(TiloPurpleCTA.gradient)
                    )
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 24)
            .accessibilityLabel("Convert a currency")
            .accessibilityHint("Double tap to return to Convert")
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 24)
    }

    private func glassIconButton(
        systemName: String,
        label: String,
        hint: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.body.weight(.semibold))
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
                .glassEffect(.regular.interactive(), in: .circle)
        }
        .buttonStyle(TiloPressableButtonStyle())
        .accessibilityLabel(label)
        .accessibilityHint(hint)
    }

    private func close() {
        onClose()
        dismiss()
    }
}

#Preview {
    CurrencyPassportView(
        onOpenConvert: {},
        onConvertCurrency: { _ in },
        onClose: {}
    )
}
