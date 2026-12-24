//
//  PassportShareSheet.swift
//  Tilo
//
//  Live 4:5 / 9:16 preview and 1-tap on-device ImageRenderer share.
//

import SwiftUI
import UIKit

struct PassportShareSheet: View {
    let stamps: [CurrencyStamp]
    let yearLabel: String
    let currencyCount: Int
    let regionCount: Int
    var onClose: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var aspect: PassportShareAspect = .portrait
    @State private var renderedImage: UIImage?

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("Share passport")
                    .font(.headline)
                    .foregroundColor(.white)
                Spacer()
                Button {
                    close()
                } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .foregroundColor(.white)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(TiloPressableButtonStyle())
                .background(
                    Circle()
                        .glassEffect()
                )
                .accessibilityLabel("Close share passport")
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            Picker("Aspect", selection: $aspect) {
                ForEach(PassportShareAspect.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .accessibilityLabel("Share card aspect")

            preview
                .padding(.horizontal, 16)
                .animation(aspectAnimation, value: aspect)

            shareButton
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color("grey800").ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear {
            renderShareImage()
        }
        .onChange(of: aspect) { _, _ in
            renderShareImage()
        }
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
                regionCount: regionCount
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
                shareLabel
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Share passport card")
        } else {
            shareLabel
                .opacity(0.55)
                .accessibilityLabel("Preparing passport card")
        }
    }

    private var shareLabel: some View {
        Text("Share passport")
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

    private var aspectAnimation: Animation {
        reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.32, dampingFraction: 1.0)
    }

    @MainActor
    private func renderShareImage() {
        let card = PassportShareCardView(
            stamps: stamps,
            yearLabel: yearLabel,
            aspect: aspect,
            currencyCount: currencyCount,
            regionCount: regionCount
        )
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        renderedImage = renderer.uiImage
    }

    private func close() {
        onClose()
        dismiss()
    }
}
