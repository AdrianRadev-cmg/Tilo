//
//  PassportShareSheet.swift
//  Tilo
//
//  Live Story / Square preview and 1-tap on-device ImageRenderer share.
//

import SwiftUI
import UIKit

struct PassportShareSheet: View {
    let stamps: [CurrencyStamp]
    let yearLabel: String
    let currencyCount: Int
    let regionCount: Int
    let conversionCount: Int
    var topCode: String? = nil
    var rarestCode: String? = nil
    var homeCode: String = "GBP"
    var tier: PassportCollectorTier = .classicNavy
    var onClose: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var aspect: PassportShareAspect = .story
    @State private var renderedImage: UIImage?

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("Share passport")
                    .font(.headline)
                    .foregroundColor(PassportTheme.primaryText)
                Spacer()
                PassportGlassCircleButton(
                    systemName: "xmark",
                    label: "Close share passport"
                ) {
                    close()
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            aspectToggle
                .padding(.horizontal, 16)

            preview
                .padding(.horizontal, 16)
                .animation(aspectAnimation, value: aspect)

            shareButton
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(PassportTheme.canvas.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .environment(\.locale, Locale(identifier: "en_GB"))
        .onAppear {
            renderShareImage()
        }
        .onChange(of: aspect) { _, _ in
            renderShareImage()
        }
    }

    private var aspectToggle: some View {
        HStack(spacing: 0) {
            ForEach(PassportShareAspect.allCases) { option in
                Button {
                    aspect = option
                } label: {
                    Text(option.title)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(PassportTheme.primaryText)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                        .background {
                            if aspect == option {
                                Capsule()
                                    .fill(Color.white.opacity(0.14))
                                    .overlay(
                                        Capsule()
                                            .stroke(Color.white.opacity(0.28), lineWidth: 0.5)
                                    )
                                    .padding(3)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(aspect == option ? .isSelected : [])
            }
        }
        .background {
            if reduceTransparency {
                Capsule().fill(Color.white.opacity(0.12))
            } else {
                Color.clear
                    .glassEffect(.regular.interactive(), in: .capsule)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Share card aspect")
    }

    private var preview: some View {
        GeometryReader { geometry in
            let cardSize = aspect.size
            let scale = min(
                geometry.size.width / cardSize.width,
                geometry.size.height / cardSize.height
            )

            shareCard
                .scaleEffect(scale)
                .frame(width: cardSize.width * scale, height: cardSize.height * scale)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .shadow(color: Color.black.opacity(0.28), radius: 16, x: 0, y: 8)
        }
    }

    private var shareCard: PassportShareCardView {
        PassportShareCardView(
            stamps: stamps,
            yearLabel: yearLabel,
            aspect: aspect,
            currencyCount: currencyCount,
            regionCount: regionCount,
            conversionCount: conversionCount,
            topCode: topCode,
            rarestCode: rarestCode,
            homeCode: homeCode,
            tier: tier
        )
    }

    @ViewBuilder
    private var shareButton: some View {
        if let renderedImage {
            ShareLink(
                item: Image(uiImage: renderedImage),
                preview: SharePreview("Currency Passport", image: Image(uiImage: renderedImage))
            ) {
                luminousShareChrome
            }
            .buttonStyle(TiloPressableButtonStyle())
            .accessibilityLabel("Share passport card")
        } else {
            luminousShareChrome
                .opacity(0.55)
                .accessibilityLabel("Preparing passport card")
        }
    }

    private var luminousShareChrome: some View {
        HStack(spacing: 8) {
            Image(systemName: "square.and.arrow.up")
                .font(.body.weight(.bold))
            Text("Share passport")
                .font(.body.weight(.bold))
        }
        .foregroundStyle(PassportTheme.luminousInk)
        .frame(maxWidth: .infinity)
        .frame(height: 52)
        .background(Capsule().fill(Color.white))
    }

    private var aspectAnimation: Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.32, dampingFraction: 1.0)
    }

    @MainActor
    private func renderShareImage() {
        let renderer = ImageRenderer(content: shareCard)
        renderer.scale = 3
        renderer.proposedSize = ProposedViewSize(aspect.size)
        renderedImage = renderer.uiImage
    }

    private func close() {
        onClose()
        dismiss()
    }
}
