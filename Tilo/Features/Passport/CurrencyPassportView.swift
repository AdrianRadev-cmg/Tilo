//
//  CurrencyPassportView.swift
//  Tilo
//
//  Flighty-grade Currency Passport dashboard, 3D medallions, and share recap.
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
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @State private var selectedYearFilter: String = "all"
    @State private var selectedRegion: PassportTravelRegion?
    @State private var selectedStamp: CurrencyStamp?
    @State private var showShareSheet = false
    @State private var showAddPast = false
    @State private var addPastPrefill: String?
    @State private var ghostPromptCode: String?
    @State private var ceremonyStamp: CurrencyStamp?
    @State private var shareYearOverride: Int??
    @State private var regionScrollTick = 0

    private var currentYear: Int {
        Calendar(identifier: .gregorian).component(.year, from: Date())
    }

    private var selectedYear: Int? {
        Int(selectedYearFilter)
    }

    private var visibleStamps: [CurrencyStamp] {
        let yearFiltered = store.stamps(inYear: selectedYear)
        guard let selectedRegion else { return yearFiltered }
        return yearFiltered.filter { $0.travelRegion == selectedRegion }
    }

    private var yearScopedStamps: [CurrencyStamp] {
        store.stamps(inYear: selectedYear)
    }

    private var yearLabel: String {
        if let selectedYear {
            return String(selectedYear)
        }
        return "ALL TIME"
    }

    private var yearPills: [Int] {
        var years = Set(store.calendarYears)
        years.insert(currentYear)
        return years.sorted(by: >)
    }

    private var displayTier: PassportCollectorTier {
        store.collectorTier
    }

    var body: some View {
        ZStack {
            PassportTheme.canvas
                .ignoresSafeArea()

            VStack(spacing: 12) {
                topBar
                    .padding(.horizontal, 16)
                yearStrip
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 14) {
                            promoCard
                                .padding(.horizontal, 16)
                            heroBento
                                .padding(.horizontal, 16)
                            insightRow
                                .padding(.horizontal, 16)
                            regionStrip
                                .id("regionFilter")
                            stampContent
                                .padding(.horizontal, 16)
                            ghostSection
                                .padding(.horizontal, 16)
                        }
                        .padding(.bottom, 16)
                        .animation(filterAnimation, value: selectedYearFilter)
                        .animation(filterAnimation, value: selectedRegion)
                    }
                    .onChange(of: regionScrollTick) { _, _ in
                        withAnimation(filterAnimation) {
                            proxy.scrollTo("regionFilter", anchor: .top)
                        }
                    }
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 16)

            if let ceremonyStamp {
                StampPressOverlay(stamp: ceremonyStamp) {
                    self.ceremonyStamp = nil
                }
            }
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
            shareSheet
        }
        .sheet(isPresented: $showAddPast) {
            AddPastCurrencySheet(
                preselectedCode: addPastPrefill,
                quoteCurrencyCode: store.homeCurrencyCode,
                onStamped: { stamp in
                    ceremonyStamp = stamp
                    store.consumeLatestUnlock()
                },
                onClose: {
                    showAddPast = false
                    addPastPrefill = nil
                }
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .accessibilityAddTraits(.isModal)
        }
        .confirmationDialog(
            ghostPromptCode.map { "Collect \($0)" } ?? "Collect currency",
            isPresented: Binding(
                get: { ghostPromptCode != nil },
                set: { if !$0 { ghostPromptCode = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let code = ghostPromptCode {
                Button("Log past trip with \(code)") {
                    addPastPrefill = code
                    showAddPast = true
                    ghostPromptCode = nil
                }
                Button("Convert to \(code) now") {
                    onConvertCurrency(code)
                    ghostPromptCode = nil
                    close()
                }
                Button("Cancel", role: .cancel) {
                    ghostPromptCode = nil
                }
            }
        }
        .onAppear {
            store.markAllViewed()
            if let code = store.latestUnlock?.currencyCode ?? newlyUnlockedCode,
               let stamp = store.stamp(for: code) {
                newlyUnlockedCode = code
                ceremonyStamp = stamp
            }
            store.consumeLatestUnlock()
        }
    }

    private var filterAnimation: Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.35, dampingFraction: 1.0)
    }

    private var topBar: some View {
        HStack(alignment: .center, spacing: 12) {
            Text("Passport")
                .font(.system(size: 30, weight: .bold))
                .tracking(-0.6)
                .foregroundColor(PassportTheme.primaryText)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 8)

            HStack(spacing: 10) {
                PassportGlassCircleButton(
                    systemName: "plus",
                    label: "Add past currency",
                    hint: "Double tap to log a currency from a past trip"
                ) {
                    addPastPrefill = nil
                    showAddPast = true
                }

                PassportGlassCircleButton(
                    systemName: "square.and.arrow.up",
                    isEnabled: !yearScopedStamps.isEmpty,
                    label: "Share passport",
                    hint: "Double tap to preview and share your passport card"
                ) {
                    shareYearOverride = nil
                    showShareSheet = true
                }

                PassportGlassCircleButton(
                    systemName: "xmark",
                    label: "Close passport",
                    hint: "Double tap to return to Settings"
                ) {
                    close()
                }
            }
        }
    }

    private var yearStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                yearPill(title: "All-Time", value: "all")
                ForEach(yearPills, id: \.self) { year in
                    yearPill(title: String(year), value: String(year))
                }
            }
        }
        .contentMargins(.horizontal, 16, for: .scrollContent)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Passport year filter")
    }

    private func yearPill(title: String, value: String) -> some View {
        let selected = selectedYearFilter == value
        return Button {
            selectedYearFilter = value
        } label: {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundColor(selected ? PassportTheme.primaryText : PassportTheme.secondaryText)
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background {
                    if selected {
                        if reduceTransparency {
                            Capsule()
                                .fill(Color.white.opacity(0.14))
                                .overlay(
                                    Capsule()
                                        .stroke(displayTier.foil.opacity(0.65), lineWidth: 1)
                                )
                        } else {
                            Color.clear
                                .glassEffect(.regular.interactive(), in: .capsule)
                                .overlay(
                                    Capsule()
                                        .stroke(displayTier.foil.opacity(0.65), lineWidth: 1)
                                )
                        }
                    } else {
                        Capsule()
                            .fill(Color.white.opacity(0.06))
                            .overlay(
                                Capsule()
                                    .stroke(Color.white.opacity(0.12), lineWidth: 0.5)
                            )
                    }
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityLabel(title)
    }

    private var promoCard: some View {
        Button(action: openPromo) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("NEW")
                        .font(.system(size: 9, weight: .bold))
                        .tracking(0.8)
                        .foregroundColor(PassportTheme.gold)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .overlay(
                            Capsule()
                                .strokeBorder(Color(passportHex: "E8C872").opacity(0.55), lineWidth: 1)
                        )

                    Text("Your \(currentYear) Passport")
                        .font(.headline.weight(.bold))
                        .foregroundColor(PassportTheme.primaryText)

                    Text(promoSubtitle)
                        .font(.footnote)
                        .foregroundColor(PassportTheme.secondaryText)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                Image("PassportBooklet3D")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 96, height: 96)
                    .rotationEffect(.degrees(-12))
                    .offset(x: 10, y: 10)
                    .shadow(color: Color.black.opacity(0.45), radius: 10, x: 0, y: 5)
                    .accessibilityHidden(true)
            }
            .padding(16)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(PassportTheme.promoSurface)
                    .overlay(
                        RadialGradient(
                            colors: [PassportTheme.gold.opacity(0.10), Color.clear],
                            center: .trailing,
                            startRadius: 4,
                            endRadius: 120
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5)
                    )
            )
        }
        .buttonStyle(TiloPressableButtonStyle())
        .accessibilityLabel("Your \(currentYear) Passport")
        .accessibilityHint("Double tap to open your passport recap")
    }

    private var promoSubtitle: String {
        if store.stamps.isEmpty {
            return "Log past trips or convert abroad to build your \(currentYear) map."
        }
        return "Your \(currentYear) currencies, your world map and a few surprises are waiting for you."
    }

    private var heroBento: some View {
        let stamps = yearScopedStamps
        let currencies = stamps.count
        let regions = store.travelRegionsUnlocked(inYear: selectedYear).count
        let conversions = store.conversionCount(inYear: selectedYear)
        let top = store.topCurrency(inYear: selectedYear)?.currencyCode ?? "—"
        let remaining = displayTier.currenciesRemaining(from: store.currencyCount)

        return VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("PASSPORT · PASS · PASAPORTE")
                            .font(.system(size: 9.5, weight: .semibold))
                            .tracking(1.6)
                            .foregroundColor(displayTier.foil.opacity(0.85))
                        Text("\(yearLabel) TILO PASSPORT")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.white)
                        Text(displayTier.displayName)
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(displayTier.foil)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(displayTier.foil.opacity(0.14)))
                    }
                    Spacer()
                    Button {
                        shareYearOverride = nil
                        showShareSheet = true
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .disabled(stamps.isEmpty)
                    .opacity(stamps.isEmpty ? 0.4 : 1)
                    .accessibilityLabel("Share passport")
                }

                HStack(alignment: .top, spacing: 16) {
                    bentoStat(label: "CURRENCIES", value: "\(currencies)", size: 28)
                    bentoStat(label: "REGIONS", value: "\(regions)/5", size: 28)
                }
                HStack(alignment: .top, spacing: 16) {
                    bentoStat(label: "CONVERSIONS", value: "\(conversions)", size: 22)
                    bentoStat(label: "TOP CURRENCY", value: top, size: 22, valueColor: displayTier.foil)
                }

                if let next = displayTier.nextTier, let threshold = displayTier.nextTierThreshold {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("\(remaining) \(remaining == 1 ? "currency" : "currencies") to \(next.displayName)")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(Color.white.opacity(0.82))
                            Spacer()
                            Text("\(store.currencyCount)/\(threshold)")
                                .font(.system(size: 12, weight: .semibold).monospacedDigit())
                                .foregroundColor(displayTier.foil)
                        }
                        GeometryReader { geometry in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.white.opacity(0.12))
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: [displayTier.foil, Color.white.opacity(0.9)],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(width: geometry.size.width * displayTier.progressToNextTier(from: store.currencyCount))
                            }
                        }
                        .frame(height: 3)
                    }
                }
            }
            .padding(.top, 18)
            .padding(.horizontal, 18)

            Button {
                shareYearOverride = nil
                showShareSheet = true
            } label: {
                HStack {
                    Text("All Currency Stats & Map")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(.white)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(Color.white.opacity(0.7))
                }
                .padding(.horizontal, 16)
                .frame(height: 44)
                .background(Color.black.opacity(0.24))
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(Color.white.opacity(0.10))
                        .frame(height: 0.5)
                }
            }
            .buttonStyle(.plain)
            .disabled(yearScopedStamps.isEmpty)
            .opacity(yearScopedStamps.isEmpty ? 0.4 : 1)
            .accessibilityLabel("All Currency Stats and Map")
        }
        .background(heroBackground)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(displayTier.foil.opacity(0.32), lineWidth: 0.75)
        )
        .shadow(color: Color.black.opacity(0.42), radius: 20, x: 0, y: 10)
    }

    private var heroBackground: some View {
        ZStack {
            LinearGradient(
                colors: displayTier.coverGradient,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            LinearGradient(
                colors: [Color.white.opacity(0.05), Color.clear],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            PassportGuillocheWatermark(color: displayTier.foil.opacity(0.07))
        }
    }

    private func bentoStat(label: String, value: String, size: CGFloat, valueColor: Color = .white) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.system(size: size, weight: .bold).monospacedDigit())
                .foregroundColor(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(Color.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var insightRow: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 12) {
                    mostUsedCard
                    nextRegionCard
                }
            } else {
                HStack(alignment: .top, spacing: 12) {
                    mostUsedCard
                    nextRegionCard
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var mostUsedCard: some View {
        let top = store.topCurrency(inYear: selectedYear)
        return insightCard(
            colors: [Color(passportHex: "0D3329"), Color(passportHex: "09231D")],
            micro: "MOST USED",
            microColor: Color(passportHex: "5FD19B"),
            hero: top.map { "\($0.flag) \($0.currencyCode)" } ?? "—",
            heroSize: 22,
            subtitle: top.map { "\($0.conversionCount) conversions · since \($0.calendarYear)" } ?? "Convert to collect a favourite",
            actionTitle: "Inspect"
        ) {
            if let top {
                selectedStamp = top
            } else {
                addPastPrefill = nil
                showAddPast = true
            }
        }
    }

    private var nextRegionCard: some View {
        let region = store.nextIncompleteRegion(inYear: selectedYear) ?? .europe
        let progress = store.regionProgress(region, inYear: selectedYear)
        return insightCard(
            colors: [Color(passportHex: "38161C"), Color(passportHex: "240E13")],
            micro: "NEXT REGION",
            microColor: Color(passportHex: "F0BE5C"),
            hero: region.rawValue,
            heroSize: 17,
            subtitle: "\(progress.stamped)/\(progress.total) flagship stamps",
            actionTitle: "Explore"
        ) {
            selectedRegion = region
            regionScrollTick += 1
        }
    }

    private func insightCard(
        colors: [Color],
        micro: String,
        microColor: Color,
        hero: String,
        heroSize: CGFloat,
        subtitle: String,
        actionTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(micro)
                    .font(.system(size: 9.5, weight: .bold))
                    .tracking(1.2)
                    .foregroundColor(microColor)
                Spacer()
                Button {
                    shareYearOverride = nil
                    showShareSheet = true
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(Color.white.opacity(0.55))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(yearScopedStamps.isEmpty)
                .opacity(yearScopedStamps.isEmpty ? 0.4 : 1)
                .accessibilityLabel("Share passport")
            }
            .padding(.horizontal, 14)

            Text(hero)
                .font(.system(size: heroSize, weight: .bold))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .padding(.horizontal, 14)

            Text(subtitle)
                .font(.caption)
                .foregroundColor(Color.white.opacity(0.72))
                .lineLimit(2)
                .padding(.horizontal, 14)

            Spacer(minLength: 0)

            Button(action: action) {
                HStack {
                    Text(actionTitle)
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(.white)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(Color.white.opacity(0.7))
                }
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(Color.black.opacity(0.24))
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(Color.white.opacity(0.10))
                        .frame(height: 0.5)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(actionTitle)
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity, minHeight: 168, maxHeight: .infinity, alignment: .topLeading)
        .background(
            LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.5)
        )
    }

    private var regionStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                regionPill(
                    title: "All · \(yearScopedStamps.count)",
                    selected: selectedRegion == nil,
                    progress: nil
                ) {
                    selectedRegion = nil
                }

                ForEach(PassportTravelRegion.allCases) { region in
                    let progress = store.regionProgress(region, inYear: selectedYear)
                    regionPill(
                        title: "\(region.rawValue) · \(progress.stamped)/\(progress.total)",
                        selected: selectedRegion == region,
                        progress: progress.total == 0 ? 0 : Double(progress.stamped) / Double(progress.total)
                    ) {
                        selectedRegion = region
                    }
                }
            }
        }
        .contentMargins(.horizontal, 16, for: .scrollContent)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Travel region filter")
    }

    private func regionPill(
        title: String,
        selected: Bool,
        progress: Double?,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let progress {
                    ZStack {
                        Circle()
                            .stroke(Color.white.opacity(0.14), lineWidth: 2)
                        Circle()
                            .trim(from: 0, to: progress)
                            .stroke(displayTier.foil, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                    .frame(width: 16, height: 16)
                }
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(selected ? PassportTheme.primaryText : PassportTheme.secondaryText)
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background {
                if selected {
                    if reduceTransparency {
                        Capsule().fill(Color.white.opacity(0.14))
                    } else {
                        Color.clear
                            .glassEffect(.regular.interactive(), in: .capsule)
                    }
                } else {
                    Capsule()
                        .fill(PassportTheme.card)
                        .overlay(
                            Capsule()
                                .stroke(Color.white.opacity(0.10), lineWidth: 0.5)
                        )
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityLabel(title)
    }

    @ViewBuilder
    private var stampContent: some View {
        if visibleStamps.isEmpty {
            if store.stamps.isEmpty {
                emptyState
            } else {
                Text("No stamps in \(selectedRegion?.rawValue ?? (yearLabel == "ALL TIME" ? "this year" : yearLabel))")
                    .font(.subheadline)
                    .foregroundColor(PassportTheme.secondaryText)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)
            }
        } else {
            stampGrid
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

    private var ghostSection: some View {
        let codes = store.ghostedDestinations(for: selectedRegion, limit: 6)
        return Group {
            if !codes.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("NEXT TO COLLECT")
                            .font(.system(size: 11, weight: .semibold))
                            .tracking(1.2)
                            .foregroundColor(PassportTheme.tertiaryText)
                        Spacer()
                        Button("+ Log past trip") {
                            addPastPrefill = nil
                            showAddPast = true
                        }
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(PassportTheme.gold)
                        .frame(minHeight: 44)
                        .accessibilityLabel("Log past trip")
                    }

                    if dynamicTypeSize.isAccessibilitySize {
                        VStack(spacing: 12) {
                            ForEach(codes, id: \.self) { code in
                                GhostedStampSocketView(currencyCode: code) {
                                    ghostPromptCode = code
                                }
                            }
                        }
                    } else {
                        let columns = [
                            GridItem(.flexible(), spacing: 12),
                            GridItem(.flexible(), spacing: 12)
                        ]
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(codes, id: \.self) { code in
                                GhostedStampSocketView(currencyCode: code) {
                                    ghostPromptCode = code
                                }
                            }
                        }
                    }
                }
                .padding(.top, 4)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Text("Your passport is ready")
                .font(.headline)
                .foregroundColor(PassportTheme.primaryText)

            Text("Log a past trip or convert any currency to collect your first stamp.")
                .font(.subheadline)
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

    private var shareSheet: some View {
        let year = shareYearOverride ?? selectedYear
        let stamps = store.stamps(inYear: year)
        let label = year.map(String.init) ?? "ALL TIME"
        return PassportShareSheet(
            stamps: stamps,
            yearLabel: label,
            currencyCount: stamps.count,
            regionCount: store.travelRegionsUnlocked(inYear: year).count,
            conversionCount: store.conversionCount(inYear: year),
            topCode: store.topCurrency(inYear: year)?.currencyCode,
            rarestCode: store.rarestCurrency(inYear: year)?.currencyCode,
            homeCode: store.homeCurrencyCode,
            tier: store.collectorTier,
            onClose: { showShareSheet = false }
        )
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .accessibilityAddTraits(.isModal)
    }

    private func openPromo() {
        if store.stamps.isEmpty {
            addPastPrefill = nil
            showAddPast = true
            return
        }
        let currentYearStamps = store.stamps(inYear: currentYear)
        if currentYearStamps.isEmpty {
            shareYearOverride = .some(nil)
        } else {
            shareYearOverride = .some(currentYear)
        }
        showShareSheet = true
    }

    private func close() {
        onClose()
        dismiss()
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
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#Preview {
    CurrencyPassportView(
        onOpenConvert: {},
        onConvertCurrency: { _ in },
        onClose: {}
    )
}
