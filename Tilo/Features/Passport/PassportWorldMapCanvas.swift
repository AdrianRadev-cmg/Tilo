//
//  PassportWorldMapCanvas.swift
//  Tilo
//
//  Procedural dotted world map, capital pins, travel arcs, and the
//  waisted passport booklet silhouette. ImageRenderer-safe: no glassEffect.
//

import SwiftUI

struct PassportBookletSilhouette: Shape {
    var waistRatio: CGFloat = 0.53
    var pinchDepth: CGFloat = 7
    var pinchHeight: CGFloat = 22
    var cornerRadius: CGFloat = 24

    func path(in rect: CGRect) -> Path {
        let radius = min(cornerRadius, min(rect.width, rect.height) / 2)
        let waistY = rect.minY + rect.height * waistRatio
        let halfPinch = pinchHeight / 2
        var path = Path()

        path.move(to: CGPoint(x: rect.minX + radius, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY + radius),
            control: CGPoint(x: rect.maxX, y: rect.minY)
        )

        path.addLine(to: CGPoint(x: rect.maxX, y: waistY - halfPinch))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: waistY + halfPinch),
            control: CGPoint(x: rect.maxX - pinchDepth, y: waistY)
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - radius, y: rect.maxY),
            control: CGPoint(x: rect.maxX, y: rect.maxY)
        )

        path.addLine(to: CGPoint(x: rect.minX + radius, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: rect.maxY - radius),
            control: CGPoint(x: rect.minX, y: rect.maxY)
        )

        path.addLine(to: CGPoint(x: rect.minX, y: waistY + halfPinch))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: waistY - halfPinch),
            control: CGPoint(x: rect.minX + pinchDepth, y: waistY)
        )
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + radius, y: rect.minY),
            control: CGPoint(x: rect.minX, y: rect.minY)
        )
        path.closeSubpath()
        return path
    }
}

struct PassportWorldMapCanvas: View {
    let stamps: [CurrencyStamp]
    let homeCode: String
    var foil: Color
    var showsArcs: Bool = true

    var body: some View {
        Canvas { context, size in
            drawContinentDots(context: context, size: size)
            if showsArcs {
                drawArcs(context: context, size: size)
            }
            drawPins(context: context, size: size)
        }
        .accessibilityHidden(true)
    }

    private func drawContinentDots(context: GraphicsContext, size: CGSize) {
        let spacing: CGFloat = 5
        var y: CGFloat = 2
        while y < size.height {
            var x: CGFloat = 2
            while x < size.width {
                let lon = Double(x / size.width) * 360 - 180
                let lat = 90 - Double(y / size.height) * 180
                if Self.isLand(lat: lat, lon: lon) {
                    let dot = Path(ellipseIn: CGRect(x: x, y: y, width: 1.6, height: 1.6))
                    context.fill(dot, with: .color(Color.white.opacity(0.14)))
                }
                x += spacing
            }
            y += spacing
        }
    }

    private func drawArcs(context: GraphicsContext, size: CGSize) {
        let home = project(CurrencyCapitalCoordinates.coordinate(for: homeCode), in: size)
        for stamp in stamps where stamp.currencyCode != homeCode {
            let destination = project(CurrencyCapitalCoordinates.coordinate(for: stamp.currencyCode), in: size)
            var path = Path()
            path.move(to: home)
            let mid = CGPoint(x: (home.x + destination.x) / 2, y: (home.y + destination.y) / 2)
            let dx = destination.x - home.x
            let dy = destination.y - home.y
            let control = CGPoint(x: mid.x - dy * 0.18, y: mid.y + dx * 0.18 - 8)
            path.addQuadCurve(to: destination, control: control)
            context.stroke(
                path,
                with: .linearGradient(
                    Gradient(colors: [foil.opacity(0.55), PassportTheme.emerald.opacity(0.75)]),
                    startPoint: home,
                    endPoint: destination
                ),
                lineWidth: 1
            )
        }
    }

    private func drawPins(context: GraphicsContext, size: CGSize) {
        var codes = stamps.map(\.currencyCode)
        if !codes.contains(homeCode) {
            codes.append(homeCode)
        }
        for code in codes {
            let point = project(CurrencyCapitalCoordinates.coordinate(for: code), in: size)
            let palette = CurrencyStampPalette.forCurrency(code)
            let halo = Path(ellipseIn: CGRect(x: point.x - 6, y: point.y - 6, width: 12, height: 12))
            context.fill(halo, with: .color(palette.ink.opacity(0.30)))
            let core = Path(ellipseIn: CGRect(x: point.x - 1.75, y: point.y - 1.75, width: 3.5, height: 3.5))
            context.fill(core, with: .color(palette.foil))
        }
    }

    private func project(_ coordinate: (lat: Double, lon: Double), in size: CGSize) -> CGPoint {
        let x = CGFloat((coordinate.lon + 180) / 360) * size.width
        let y = CGFloat((90 - coordinate.lat) / 180) * size.height
        return CGPoint(x: x, y: y)
    }

    private static func isLand(lat: Double, lon: Double) -> Bool {
        continents.contains { contains(lat: lat, lon: lon, polygon: $0) }
    }

    private static func contains(lat: Double, lon: Double, polygon: [(Double, Double)]) -> Bool {
        var inside = false
        var j = polygon.count - 1
        for i in 0..<polygon.count {
            let yi = polygon[i].0
            let xi = polygon[i].1
            let yj = polygon[j].0
            let xj = polygon[j].1
            let intersects = ((yi > lat) != (yj > lat))
                && (lon < (xj - xi) * (lat - yi) / ((yj - yi) == 0 ? 0.0001 : (yj - yi)) + xi)
            if intersects { inside.toggle() }
            j = i
        }
        return inside
    }

    /// Coarse continent polygons as (lat, lon) rings.
    private static let continents: [[(Double, Double)]] = [
        // North America
        [(72, -168), (70, -140), (70, -90), (62, -78), (52, -56), (47, -53), (45, -66), (30, -81), (25, -80), (25, -97), (16, -93), (15, -88), (8, -80), (8, -77), (15, -92), (22, -106), (32, -117), (48, -125), (58, -137), (60, -148), (54, -165), (64, -168)],
        // South America
        [(12, -72), (8, -62), (4, -52), (-5, -35), (-23, -42), (-34, -53), (-46, -67), (-55, -68), (-52, -74), (-18, -70), (-5, -80), (1, -79), (8, -77)],
        // Europe
        [(71, 28), (70, 20), (62, 5), (58, 6), (54, 8), (51, 2), (43, -9), (36, -6), (36, -5), (41, 3), (43, 7), (41, 16), (38, 16), (40, 19), (45, 13), (45, 30), (41, 29), (36, 28), (36, 36), (41, 29), (46, 32), (54, 20), (60, 24), (65, 25)],
        // Africa
        [(37, -6), (32, 10), (32, 25), (31, 32), (22, 37), (12, 43), (11, 51), (-1, 42), (-12, 40), (-26, 33), (-34, 26), (-34, 18), (-22, 14), (-5, 12), (4, 8), (6, 3), (5, -4), (10, -15), (15, -17), (21, -17), (28, -13), (35, -6)],
        // Asia
        [(42, 28), (41, 29), (36, 36), (30, 48), (25, 57), (25, 62), (20, 70), (8, 77), (6, 80), (8, 98), (1, 104), (7, 117), (22, 114), (22, 120), (31, 122), (35, 129), (35, 140), (45, 142), (54, 142), (62, 163), (66, 170), (70, 180), (72, 140), (73, 80), (70, 60), (66, 44), (55, 38), (47, 40)],
        // Oceania
        [(-11, 113), (-14, 126), (-12, 136), (-11, 142), (-18, 146), (-28, 153), (-38, 148), (-39, 144), (-35, 136), (-32, 115), (-22, 114), (-16, 123)],
        // New Zealand
        [(-34, 172), (-37, 176), (-41, 175), (-46, 167), (-47, 167), (-41, 174)]
    ]
}
