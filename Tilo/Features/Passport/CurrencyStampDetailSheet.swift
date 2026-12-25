//
//  CurrencyStampDetailSheet.swift
//  Tilo
//
//  Interactive 3D medallion, provenance, trip notes, live rate, and Convert CTA.
//

import SwiftUI

struct CurrencyStampDetailSheet: View {
    let stamp: CurrencyStamp
    var onConvert: (String) -> Void
    var onClose: () -> Void
    var onDeleted: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var store = CurrencyPassportStore.shared
    @State private var currentRate: Double?
    @State private var isLoadingRate = false
    @State private var tiltOffset: CGSize = .zero
    @State private var isEditingNote = false
    @State private var draftNote = ""
    @State private var showDeleteConfirm = false

    private var liveStamp: CurrencyStamp {
        store.stamp(for: stamp.currencyCode) ?? stamp
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                heroStage

                VStack(spacing: 6) {
                    Text(liveStamp.currencyName)
                        .font(.title2.weight(.bold))
                        .foregroundColor(PassportTheme.primaryText)
                    Text("\(liveStamp.currencyCode) · \(liveStamp.countryName) · Stamped \(CurrencyPassportFormat.longDate(liveStamp.firstStampedAt))")
                        .font(.footnote)
                        .foregroundColor(PassportTheme.secondaryText)
                        .multilineTextAlignment(.center)
                    provenancePill
                }

                tripNoteCard
                rateCard

                PassportGlassPrimaryButton(
                    title: "Convert to \(liveStamp.currencyCode)",
                    systemImage: "arrow.left.arrow.right",
                    tintColor: liveStamp.palette.enamelTop
                ) {
                    onConvert(liveStamp.currencyCode)
                    close()
                }
                .accessibilityLabel("Convert to \(liveStamp.currencyCode)")

                if liveStamp.isBackfilled {
                    Button("Remove from passport") {
                        showDeleteConfirm = true
                    }
                    .font(.body.weight(.semibold))
                    .foregroundColor(PassportTheme.coral)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .accessibilityLabel("Remove from passport")
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(PassportTheme.detailCanvas.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .environment(\.locale, Locale(identifier: "en_GB"))
        .task {
            draftNote = liveStamp.tripNote ?? ""
            await refreshCurrentRate()
        }
        .confirmationDialog(
            "Remove \(liveStamp.currencyCode) from your passport?",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Remove from passport", role: .destructive) {
                store.deleteStamp(code: liveStamp.currencyCode)
                onDeleted?()
                close()
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var provenancePill: some View {
        Text(liveStamp.isBackfilled ? "Added from past trip" : "Stamped live")
            .font(.system(size: 11, weight: .medium))
            .foregroundColor(PassportTheme.secondaryText)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(PassportTheme.provenance)
            )
            .accessibilityLabel(liveStamp.isBackfilled ? "Added from past trip" : "Stamped live")
    }

    private var heroStage: some View {
        CurrencyStampView(
            currencyCode: liveStamp.currencyCode,
            symbol: liveStamp.symbol,
            regionCode: liveStamp.regionCode,
            stampedAt: liveStamp.firstStampedAt,
            width: 196,
            appliesTilt: false,
            specularShift: reduceMotion ? .zero : tiltOffset
        )
        .rotation3DEffect(
            .degrees(reduceMotion ? 0 : tiltX),
            axis: (x: 0, y: 1, z: 0),
            perspective: 0.55
        )
        .rotation3DEffect(
            .degrees(reduceMotion ? 0 : tiltY),
            axis: (x: 1, y: 0, z: 0),
            perspective: 0.55
        )
        .gesture(tiltGesture)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(PassportTheme.card)
                .overlay(
                    RadialGradient(
                        colors: [liveStamp.palette.wash.opacity(0.32), Color.clear],
                        center: .center,
                        startRadius: 8,
                        endRadius: 160
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(liveStamp.palette.enamelTop.opacity(0.28), lineWidth: 0.5)
                )
        )
        .accessibilityLabel("\(liveStamp.currencyCode) stamp")
        .accessibilityHint(reduceMotion ? "" : "Drag to tilt the medallion")
    }

    private var tiltX: Double {
        min(14, max(-14, Double(tiltOffset.width / 8)))
    }

    private var tiltY: Double {
        min(14, max(-14, Double(-tiltOffset.height / 8)))
    }

    private var tiltGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard !reduceMotion else { return }
                tiltOffset = value.translation
            }
            .onEnded { _ in
                withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                    tiltOffset = .zero
                }
            }
    }

    private var tripNoteCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if isEditingNote {
                HStack {
                    TextField("e.g. Tokyo autumn trip", text: $draftNote)
                        .onChange(of: draftNote) { _, newValue in
                            if newValue.count > 40 {
                                draftNote = String(newValue.prefix(40))
                            }
                        }
                        .foregroundColor(PassportTheme.primaryText)
                    Button("Save") {
                        store.updateTripNote(for: liveStamp.currencyCode, note: draftNote)
                        isEditingNote = false
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(PassportTheme.primaryText)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 32)
                    .background {
                        if reduceTransparency {
                            Capsule().fill(Color.white.opacity(0.14))
                        } else {
                            Color.clear
                                .glassEffect(.regular.interactive(), in: .capsule)
                        }
                    }
                    .frame(minHeight: 44)
                    .accessibilityLabel("Save trip note")
                }
            } else {
                Button {
                    draftNote = liveStamp.tripNote ?? ""
                    isEditingNote = true
                } label: {
                    HStack {
                        Text(liveStamp.tripNote ?? "+ Add a trip note")
                            .font(.subheadline)
                            .foregroundColor(liveStamp.tripNote == nil ? PassportTheme.gold : PassportTheme.primaryText)
                        Spacer()
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(liveStamp.tripNote ?? "Add a trip note")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(PassportTheme.card)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.5)
                )
        )
    }

    private var rateCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text(liveStamp.isBackfilled && liveStamp.rateWhenStamped == 0 ? "Logged from past trip" : "Rate when stamped")
                    .font(.footnote)
                    .foregroundColor(PassportTheme.secondaryText)
                if liveStamp.isBackfilled && liveStamp.rateWhenStamped == 0 {
                    Text("Logged from past trip")
                        .font(.headline)
                        .foregroundColor(PassportTheme.primaryText)
                } else {
                    Text("1 \(liveStamp.quoteCurrencyCode) = \(CurrencyPassportFormat.wiseRate(liveStamp.rateWhenStamped)) \(liveStamp.currencyCode)")
                        .font(.headline.monospacedDigit())
                        .foregroundColor(PassportTheme.primaryText)
                }
            }
            .padding(.vertical, 12)

            hairline

            liveRateRow
                .padding(.vertical, 12)

            hairline

            HStack {
                Text("Conversions: \(liveStamp.conversionCount)")
                    .font(.footnote)
                    .foregroundColor(PassportTheme.secondaryText)
                Spacer()
                Text("Last converted: \(CurrencyPassportFormat.relativeDay(liveStamp.lastConvertedAt))")
                    .font(.footnote)
                    .foregroundColor(PassportTheme.primaryText)
            }
            .padding(.vertical, 12)
        }
        .padding(.horizontal, 16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(PassportTheme.card)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.5)
                )
        )
    }

    private var liveRateRow: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Live rate")
                    .font(.footnote)
                    .foregroundColor(PassportTheme.secondaryText)
                if isLoadingRate && currentRate == nil {
                    ProgressView()
                        .tint(PassportTheme.primaryText)
                } else if let currentRate {
                    Text("1 \(liveStamp.quoteCurrencyCode) = \(CurrencyPassportFormat.wiseRate(currentRate)) \(liveStamp.currencyCode)")
                        .font(.headline.monospacedDigit())
                        .foregroundColor(PassportTheme.primaryText)
                } else {
                    Text("Unavailable")
                        .font(.subheadline)
                        .foregroundColor(PassportTheme.secondaryText)
                }
            }

            Spacer()

            if let currentRate,
               liveStamp.rateWhenStamped > 0,
               let percent = CurrencyPassportFormat.deltaPercent(liveStamp.rateWhenStamped, current: currentRate) {
                deltaPill(percent)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func deltaPill(_ percent: Double) -> some View {
        let positive = percent > 0.05
        let negative = percent < -0.05
        let accent = positive ? PassportTheme.emerald : (negative ? PassportTheme.coral : PassportTheme.secondaryText)
        let symbol = positive ? "arrow.up.right" : (negative ? "arrow.down.right" : "arrow.right")

        return HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.caption2.weight(.semibold))
            Text(CurrencyPassportFormat.deltaCopy(percent))
                .font(.caption.weight(.semibold).monospacedDigit())
        }
        .foregroundColor(accent)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(accent.opacity(0.14))
        )
        .accessibilityLabel(deltaAccessibility(percent))
    }

    private var hairline: some View {
        Rectangle()
            .fill(Color.white.opacity(0.07))
            .frame(height: 0.5)
    }

    private func deltaAccessibility(_ percent: Double) -> String {
        if percent > 0.05 {
            return "Rate up \(CurrencyPassportFormat.deltaCopy(percent))"
        }
        if percent < -0.05 {
            return "Rate down \(CurrencyPassportFormat.deltaCopy(percent))"
        }
        return "Rate unchanged"
    }

    private func refreshCurrentRate() async {
        isLoadingRate = true
        currentRate = await ExchangeRateService.shared.getRate(
            from: liveStamp.quoteCurrencyCode,
            to: liveStamp.currencyCode
        )
        isLoadingRate = false
    }

    private func close() {
        onClose()
        dismiss()
    }
}
