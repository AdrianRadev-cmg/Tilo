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
    var onClose: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var aspect: PassportShareAspect = .story
    @State private var renderedImage: UIImage?

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("Share passport")
                    .font(.headline)
                    .foregroundColor(PassportTheme.primaryText)
                Spacer()
                Button {
                    close()
                } label: {
                    Image(systemName: "xmark")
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
                .accessibilityLabel("Close share passport")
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
            Color.clear
                .glassEffect(.regular, in: .capsule)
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

            PassportShareCardView(
                stamps: stamps,
                yearLabel: yearLabel,
                aspect: aspect,
                currencyCount: currencyCount,
                regionCount: regionCount,
                conversionCount: conversionCount
            )
            .scaleEffect(scale)
            .frame(width: cardSize.width * scale, height: cardSize.height * scale)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .shadow(color: Color.black.opacity(0.28), radius: 16, x: 0, y: 8)
        }
    }

    @ViewBuilder
    private var shareButton: some View {
        if let renderedImage {
            ShareLink(
                item: Image(uiImage: renderedImage),
                preview: SharePreview("Currency Passport", image: Image(uiImage: renderedImage))
            ) {
                PassportGlassPrimaryChrome(
                    title: "Share passport",
                    systemImage: "square.and.arrow.up",
                    tintColor: PassportTheme.gold,
                    tintOpacity: 0.24
                )
            }
            .buttonStyle(TiloPressableButtonStyle())
            .accessibilityLabel("Share passport card")
        } else {
            PassportGlassPrimaryChrome(
                title: "Share passport",
                systemImage: "square.and.arrow.up",
                tintColor: PassportTheme.gold,
                tintOpacity: 0.24
            )
            .opacity(0.55)
            .accessibilityLabel("Preparing passport card")
        }
    }

    private var aspectAnimation: Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.32, dampingFraction: 1.0)
    }

    @MainActor
    private func renderShareImage() {
        let card = PassportShareCardView(
            stamps: stamps,
            yearLabel: yearLabel,
            aspect: aspect,
            currencyCount: currencyCount,
            regionCount: regionCount,
            conversionCount: conversionCount
        )
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        renderer.proposedSize = ProposedViewSize(aspect.size)
        renderedImage = renderer.uiImage
    }

    private func close() {
        onClose()
        dismiss()
    }
}
