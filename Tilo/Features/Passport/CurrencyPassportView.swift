//
//  CurrencyPassportView.swift
//  Tilo
//
//  Flighty-grade Currency Passport booklet, editorial stamp cards, and share.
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
        return "ALL TIME"
    }

    private var earliestYear: Int? {
        store.stamps.map(\.calendarYear).min()
    }

    var body: some View {
        ZStack {
            PassportTheme.canvas
                .ignoresSafeArea()

            VStack(spacing: 16) {
                topBar
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        PassportCoverHeaderCard(
                            yearFilter: $selectedYearFilter,
                            availableYears: store.calendarYears,
                            summary: CurrencyPassportFormat.travellerSummary(
                                currencies: visibleStamps.count,
                                regions: store.regionCount(inYear: selectedYear),
                                sinceYear: selectedYear ?? earliestYear
                            )
                        )

                        statsTiles

                        stampContent
                    }
                    .padding(.bottom, 16)
                    .animation(filterAnimation, value: selectedYearFilter)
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
                conversionCount: store.conversionCount(inYear: selectedYear),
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

    private var filterAnimation: Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.35, dampingFraction: 1.0)
    }

    private var topBar: some View {
        HStack(alignment: .center, spacing: 12) {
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

    private var statsTiles: some View {
        let currencies = visibleStamps.count
        let regions = store.regionCount(inYear: selectedYear)
        let conversions = store.conversionCount(inYear: selectedYear)

        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 10) {
                    statTile(icon: "banknote.fill", value: currencies, label: "Currencies", accent: PassportTheme.emerald)
                    statTile(icon: "globe", value: regions, label: "Regions", accent: PassportTheme.cobalt)
                    statTile(icon: "arrow.left.arrow.right", value: conversions, label: "Conversions", accent: PassportTheme.coral)
                }
            } else {
                HStack(spacing: 10) {
                    statTile(icon: "banknote.fill", value: currencies, label: "Currencies", accent: PassportTheme.emerald)
                    statTile(icon: "globe", value: regions, label: "Regions", accent: PassportTheme.cobalt)
                    statTile(icon: "arrow.left.arrow.right", value: conversions, label: "Conversions", accent: PassportTheme.coral)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(currencies) \(currencies == 1 ? "currency" : "currencies"), \(regions) \(regions == 1 ? "region" : "regions"), \(conversions) \(conversions == 1 ? "conversion" : "conversions")")
    }

    private func statTile(icon: String, value: Int, label: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(accent)
            Text("\(value)")
                .font(.system(size: 24, weight: .bold).monospacedDigit())
                .foregroundColor(accent)
                .contentTransition(reduceMotion ? .opacity : .numericText())
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(PassportTheme.secondaryText)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(PassportTheme.card)
                .overlay(
                    RadialGradient(
                        colors: [accent.opacity(0.12), Color.clear],
                        center: .topLeading,
                        startRadius: 2,
                        endRadius: 90
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.5)
                )
        )
    }

    @ViewBuilder
    private var stampContent: some View {
        if store.stamps.isEmpty {
            emptyState
        } else if visibleStamps.isEmpty {
            Text("No stamps in \(yearLabel == "ALL TIME" ? "this year" : yearLabel)")
                .font(.subheadline)
                .foregroundColor(PassportTheme.secondaryText)
                .frame(maxWidth: .infinity)
                .padding(.top, 12)
        } else {
            stampGrid
                .padding(.bottom, 12)
        }
    }

    private var stampGrid: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 12) {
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
                    GridItem(.flexible(), spacing: 12),
                    GridItem(.flexible(), spacing: 12)
                ]
                LazyVGrid(columns: columns, spacing: 12) {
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
        VStack(spacing: 16) {
            ZStack {
                CurrencyStampView(currencyCode: "GBP", width: 92, presentation: .ghost, appliesTilt: false)
                    .rotationEffect(.degrees(-6))
                    .offset(x: -36)
                CurrencyStampView(currencyCode: "JPY", width: 92, presentation: .ghost, appliesTilt: false)
                CurrencyStampView(currencyCode: "EUR", width: 92, presentation: .ghost, appliesTilt: false)
                    .rotationEffect(.degrees(6))
                    .offset(x: 36)
            }
            .frame(height: 108)
            .accessibilityHidden(true)

            Text("Your passport is ready")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(PassportTheme.primaryText)

            Text("Convert any currency on the home screen to collect your first authentic banknote stamp.")
                .font(.system(size: 14))
                .foregroundColor(PassportTheme.secondaryText)
                .multilineTextAlignment(.center)
                .lineLimit(3)

            PassportGlassPrimaryButton(
                title: "Start converting",
                systemImage: "arrow.left.arrow.right"
            ) {
                onOpenConvert()
                close()
            }
            .accessibilityLabel("Start converting")
            .accessibilityHint("Double tap to return to Convert")
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(PassportTheme.card)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.5)
                )
        )
        .padding(.top, 4)
    }

    private func glassIconButton(
        systemName: String,
        label: String,
        hint: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(PassportTheme.primaryText)
                .frame(width: 44, height: 44)
                .background {
                    Color.clear
                        .glassEffect(.regular.interactive(), in: .circle)
                }
                .contentShape(Circle())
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

struct PassportCoverHeaderCard: View {
    @Binding var yearFilter: String
    let availableYears: [Int]
    let summary: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 10) {
                ZStack {
                    Circle()
                        .fill(PassportTheme.gold.opacity(0.12))
                    Circle()
                        .stroke(PassportTheme.gold.opacity(0.7), lineWidth: 0.75)
                    Image(systemName: "globe.europe.africa.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(PassportTheme.gold)
                }
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)

                Text("TILO PASSPORT")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(2.0)
                    .foregroundColor(PassportTheme.gold)

                Spacer(minLength: 8)

                if availableYears.count > 1 {
                    yearMenu
                } else {
                    Text("NO. 01")
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .foregroundColor(PassportTheme.gold.opacity(0.60))
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Currency Passport")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .tracking(-0.4)
                    .foregroundColor(PassportTheme.primaryText)
                    .accessibilityAddTraits(.isHeader)

                Text(summary)
                    .font(.system(size: 14))
                    .foregroundColor(PassportTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 16)

            Rectangle()
                .fill(PassportTheme.gold.opacity(0.16))
                .frame(height: 0.5)
                .padding(.top, 14)
        }
        .padding(20)
        .background(coverBackground)
        .overlay(alignment: .bottomTrailing) {
            PassportGuillocheWatermark()
                .frame(width: 168, height: 120)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            PassportTheme.gold.opacity(0.38),
                            Color.white.opacity(0.10),
                            PassportTheme.gold.opacity(0.12)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.75
                )
        )
        .shadow(color: Color.black.opacity(0.42), radius: 20, x: 0, y: 10)
    }

    private var yearMenu: some View {
        Menu {
            Button("All time") { yearFilter = "all" }
            ForEach(availableYears, id: \.self) { year in
                Button(String(year)) { yearFilter = String(year) }
            }
        } label: {
            HStack(spacing: 6) {
                Text(yearFilter == "all" ? "All time" : yearFilter)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(PassportTheme.primaryText)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(PassportTheme.gold)
            }
            .padding(.horizontal, 12)
            .frame(height: 32)
            .frame(minHeight: 44)
            .background {
                Color.clear
                    .glassEffect(.regular.interactive(), in: .capsule)
            }
        }
        .accessibilityLabel("Passport year, \(yearFilter == "all" ? "All time" : yearFilter)")
    }

    private var coverBackground: some View {
        LinearGradient(
            colors: [PassportTheme.coverTop, PassportTheme.coverMid, PassportTheme.coverBottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

struct PassportGuillocheWatermark: View {
    var color: Color = PassportTheme.gold.opacity(0.055)

    var body: some View {
        Canvas { context, size in
            let centre = CGPoint(x: size.width * 0.72, y: size.height * 0.62)
            for index in 0..<6 {
                let inset = CGFloat(index) * 9
                let rect = CGRect(
                    x: centre.x - 54 + inset,
                    y: centre.y - 34 + inset * 0.7,
                    width: 108 - inset * 2,
                    height: 68 - inset * 1.4
                )
                context.stroke(
                    Path(ellipseIn: rect),
                    with: .color(color),
                    lineWidth: 0.75
                )
            }
        }
    }
}

#Preview {
    CurrencyPassportView(
        onOpenConvert: {},
        onConvertCurrency: { _ in },
        onClose: {}
    )
}
