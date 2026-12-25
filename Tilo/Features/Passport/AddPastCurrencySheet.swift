//
//  AddPastCurrencySheet.swift
//  Tilo
//
//  Flighty-style backfill flow for currencies used on past trips.
//

import SwiftUI

struct AddPastCurrencySheet: View {
    var preselectedCode: String? = nil
    var quoteCurrencyCode: String = "GBP"
    var onStamped: (CurrencyStamp) -> Void
    var onClose: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var store = CurrencyPassportStore.shared
    @State private var query = ""
    @State private var selected: Currency?
    @State private var selectedMonth: Int
    @State private var selectedYear: Int
    @State private var tripNote = ""
    @State private var isSaving = false

    private let calendar = Calendar(identifier: .gregorian)
    private let currentYear: Int
    private let years: [Int]

    init(
        preselectedCode: String? = nil,
        quoteCurrencyCode: String = "GBP",
        onStamped: @escaping (CurrencyStamp) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.preselectedCode = preselectedCode
        self.quoteCurrencyCode = quoteCurrencyCode
        self.onStamped = onStamped
        self.onClose = onClose

        let now = Date()
        let calendar = Calendar(identifier: .gregorian)
        let year = calendar.component(.year, from: now)
        currentYear = year
        years = Array((2018...year).reversed())
        var month = calendar.component(.month, from: now)
        var yearValue = year
        var note = ""
        if let preselectedCode,
           let currency = Currency.allCurrenciesSorted.first(where: { $0.code == preselectedCode.uppercased() }) {
            _selected = State(initialValue: currency)
            if let existing = CurrencyPassportStore.shared.stamp(for: currency.code) {
                note = existing.tripNote ?? ""
                yearValue = calendar.component(.year, from: existing.firstStampedAt)
                month = calendar.component(.month, from: existing.firstStampedAt)
            }
        } else {
            _selected = State(initialValue: nil)
        }
        _selectedMonth = State(initialValue: month)
        _selectedYear = State(initialValue: min(max(yearValue, 2018), year))
        _tripNote = State(initialValue: note)
    }

    private var filteredCurrencies: [Currency] {
        let source = Currency.allCurrenciesSorted
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return source }
        return source.filter {
            $0.code.localizedCaseInsensitiveContains(trimmed)
                || $0.name.localizedCaseInsensitiveContains(trimmed)
        }
    }

    private var alreadyCollected: Bool {
        guard let selected else { return false }
        return store.stamp(for: selected.code) != nil
    }

    var body: some View {
        VStack(spacing: 16) {
            header
            if let selected {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        selectedPreview(selected)
                        dateSection
                        noteSection
                    }
                    .padding(.bottom, 12)
                }
            } else {
                searchField
                currencyList
            }
        }
        .safeAreaInset(edge: .bottom) {
            if selected != nil {
                PassportLuminousPrimaryButton(
                    title: alreadyCollected ? "Update Stamp" : "Stamp Passport"
                ) {
                    Task { await stampSelected() }
                }
                .disabled(isSaving)
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
                .background(PassportTheme.entrySurface)
                .accessibilityLabel(alreadyCollected ? "Update stamp" : "Stamp passport")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(PassportTheme.entrySurface.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .environment(\.locale, Locale(identifier: "en_GB"))
    }

    private var header: some View {
        HStack {
            Text("Add Past Currency")
                .font(.title3.weight(.bold))
                .foregroundColor(PassportTheme.primaryText)
            Spacer()
            PassportGlassCircleButton(
                systemName: "xmark",
                label: "Close add past currency",
                hint: "Double tap to return to Passport"
            ) {
                close()
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var searchField: some View {
        TextField("Search currency or country", text: $query)
            .textInputAutocapitalization(.never)
            .disableAutocorrection(true)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(PassportTheme.card)
            )
            .foregroundColor(PassportTheme.primaryText)
            .padding(.horizontal, 16)
            .accessibilityLabel("Search currency or country")
    }

    private var currencyList: some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 0) {
                ForEach(filteredCurrencies) { currency in
                    Button {
                        selected = currency
                        prefillExistingStamp(for: currency.code)
                    } label: {
                        HStack(spacing: 12) {
                            Text(currency.flag)
                                .font(.title3)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(currency.code)
                                    .font(.headline)
                                    .foregroundColor(PassportTheme.primaryText)
                                Text(currency.name)
                                    .font(.footnote)
                                    .foregroundColor(PassportTheme.secondaryText)
                            }
                            Spacer()
                            if store.stamp(for: currency.code) != nil {
                                Text("Stamped")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundColor(PassportTheme.gold)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(
                                        Capsule()
                                            .fill(PassportTheme.gold.opacity(0.14))
                                    )
                            }
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 52)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(currency.name), \(currency.code)\(store.stamp(for: currency.code) != nil ? ", stamped" : "")")
                }
            }
        }
    }

    private func selectedPreview(_ currency: Currency) -> some View {
        VStack(spacing: 12) {
            CurrencyStampView(
                currencyCode: currency.code,
                symbol: BanknoteCatalog.currencySymbol(for: currency.code),
                width: 132
            )
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(currency.code)
                        .font(.headline)
                        .foregroundColor(PassportTheme.primaryText)
                    Text(currency.name)
                        .font(.footnote)
                        .foregroundColor(PassportTheme.secondaryText)
                }
                Spacer()
                Button("Change") {
                    selected = nil
                    tripNote = ""
                }
                .font(.footnote.weight(.semibold))
                .foregroundColor(PassportTheme.gold)
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityLabel("Change currency")
            }
            .padding(.horizontal, 16)
        }
        .padding(.top, 8)
    }

    private var dateSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("When did you use it?")
                .font(.footnote.weight(.semibold))
                .foregroundColor(PassportTheme.secondaryText)

            Menu {
                ForEach(1...12, id: \.self) { month in
                    Button(monthName(month)) {
                        selectedMonth = month
                        clampFutureDate()
                    }
                }
            } label: {
                HStack {
                    Text(monthName(selectedMonth))
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(PassportTheme.primaryText)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(PassportTheme.secondaryText)
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(PassportTheme.card)
                )
            }
            .accessibilityLabel("Month, \(monthName(selectedMonth))")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(years, id: \.self) { year in
                        Button {
                            selectedYear = year
                            clampFutureDate()
                        } label: {
                            Text(String(year))
                                .font(.footnote.weight(.semibold).monospacedDigit())
                                .foregroundColor(selectedYear == year ? PassportTheme.primaryText : PassportTheme.secondaryText)
                                .padding(.horizontal, 12)
                                .frame(height: 32)
                                .background {
                                    if selectedYear == year {
                                        if reduceTransparency {
                                            Capsule().fill(Color.white.opacity(0.14))
                                        } else {
                                            Color.clear
                                                .glassEffect(.regular.interactive(), in: .capsule)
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
                        .accessibilityAddTraits(selectedYear == year ? .isSelected : [])
                        .accessibilityLabel("Year \(year)")
                    }
                }
            }
        }
        .padding(.horizontal, 16)
    }

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Trip note")
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(PassportTheme.secondaryText)
                Spacer()
                if !tripNote.isEmpty {
                    Text("\(tripNote.count)/40")
                        .font(.caption2.monospacedDigit())
                        .foregroundColor(PassportTheme.tertiaryText)
                }
            }
            TextField("e.g. Tokyo autumn trip", text: $tripNote)
                .onChange(of: tripNote) { _, newValue in
                    if newValue.count > 40 {
                        tripNote = String(newValue.prefix(40))
                    }
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(PassportTheme.card)
                )
                .foregroundColor(PassportTheme.primaryText)
                .accessibilityLabel("Trip note, optional")
        }
        .padding(.horizontal, 16)
    }

    private func prefillExistingStamp(for code: String) {
        guard let existing = store.stamp(for: code) else {
            tripNote = ""
            return
        }
        tripNote = existing.tripNote ?? ""
        selectedYear = min(max(calendar.component(.year, from: existing.firstStampedAt), 2018), currentYear)
        selectedMonth = calendar.component(.month, from: existing.firstStampedAt)
        clampFutureDate()
    }

    private func monthName(_ month: Int) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        return formatter.monthSymbols[month - 1]
    }

    private func clampFutureDate() {
        let now = Date()
        let nowYear = calendar.component(.year, from: now)
        let nowMonth = calendar.component(.month, from: now)
        if selectedYear > nowYear {
            selectedYear = nowYear
        }
        if selectedYear == nowYear && selectedMonth > nowMonth {
            selectedMonth = nowMonth
        }
    }

    private func stampedDate() -> Date {
        clampFutureDate()
        var components = DateComponents()
        components.year = selectedYear
        components.month = selectedMonth
        components.day = 1
        let date = calendar.date(from: components) ?? Date()
        return min(date, Date())
    }

    @MainActor
    private func stampSelected() async {
        guard let selected else { return }
        isSaving = true
        let rate = await ExchangeRateService.shared.getRate(from: quoteCurrencyCode, to: selected.code) ?? 0
        let stamp = store.addPastCurrency(
            code: selected.code,
            name: selected.name,
            quoteCurrencyCode: quoteCurrencyCode,
            rate: rate,
            stampedAt: stampedDate(),
            tripNote: tripNote
        )
        isSaving = false
        onStamped(stamp)
        close()
    }

    private func close() {
        onClose()
        dismiss()
    }
}
