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
        let tangent = halfPinch * 0.55
        var path = Path()

        path.move(to: CGPoint(x: rect.minX + radius, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY + radius),
            control: CGPoint(x: rect.maxX, y: rect.minY)
        )

        path.addLine(to: CGPoint(x: rect.maxX, y: waistY - halfPinch))
        path.addCurve(
            to: CGPoint(x: rect.maxX - pinchDepth, y: waistY),
            control1: CGPoint(x: rect.maxX, y: waistY - halfPinch + tangent),
            control2: CGPoint(x: rect.maxX - pinchDepth, y: waistY - tangent)
        )
        path.addCurve(
            to: CGPoint(x: rect.maxX, y: waistY + halfPinch),
            control1: CGPoint(x: rect.maxX - pinchDepth, y: waistY + tangent),
            control2: CGPoint(x: rect.maxX, y: waistY + halfPinch - tangent)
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
        path.addCurve(
            to: CGPoint(x: rect.minX + pinchDepth, y: waistY),
            control1: CGPoint(x: rect.minX, y: waistY + halfPinch - tangent),
            control2: CGPoint(x: rect.minX + pinchDepth, y: waistY + tangent)
        )
        path.addCurve(
            to: CGPoint(x: rect.minX, y: waistY - halfPinch),
            control1: CGPoint(x: rect.minX + pinchDepth, y: waistY - tangent),
            control2: CGPoint(x: rect.minX, y: waistY - halfPinch + tangent)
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

    private let latMax = 78.0
    private let latMin = -56.0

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
        let spacing: CGFloat = 3.6
        let latSpan = latMax - latMin
        var y: CGFloat = 2
        while y < size.height {
            var x: CGFloat = 2
            while x < size.width {
                let lon = Double(x / size.width) * 360 - 180
                let lat = latMax - Double(y / size.height) * latSpan
                if Self.isLand(lat: lat, lon: lon) {
                    let dot = Path(ellipseIn: CGRect(x: x, y: y, width: 1.45, height: 1.45))
                    context.fill(dot, with: .color(Color.white.opacity(0.20)))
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
            let dist = hypot(destination.x - home.x, destination.y - home.y)
            let lift = min(56, dist * 0.22)
            let control = CGPoint(x: mid.x, y: max(4, mid.y - lift))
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
        let latSpan = latMax - latMin
        let clampedLat = min(latMax, max(latMin, coordinate.lat))
        let x = CGFloat((coordinate.lon + 180) / 360) * size.width
        let y = CGFloat((latMax - clampedLat) / latSpan) * size.height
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

    /// Visually verified continent and island polygons as (lat, lon) rings.
    private static let continents: [[(Double, Double)]] = [
        [(70, -166), (71, -156), (70, -138), (69, -125), (68, -108), (66, -94), (62, -92), (57, -92), (52, -80), (60, -78), (62, -74), (58, -64), (52, -55), (47, -53), (44, -64), (45, -67), (41, -70), (39, -74), (35, -75), (30, -81), (25, -80), (26, -82), (30, -85), (29, -90), (26, -97), (21, -97), (19, -91), (21, -87), (16, -88), (14, -83), (10, -83), (8, -77), (8, -80), (10, -85), (14, -92), (16, -98), (20, -105), (24, -107), (31, -114), (24, -110), (28, -114), (33, -118), (38, -123), (42, -124), (48, -125), (54, -131), (59, -138), (61, -150), (55, -162), (60, -166), (65, -168)],
        [(82, -35), (80, -18), (74, -20), (68, -28), (60, -44), (65, -53), (73, -56), (78, -68), (81, -54)],
        [(23, -84), (22, -78), (20, -74), (20, -77), (22, -83)],
        [(12, -72), (10, -67), (9, -61), (5, -52), (0, -49), (-5, -35), (-10, -36), (-15, -39), (-22, -41), (-25, -48), (-33, -53), (-38, -58), (-42, -64), (-48, -66), (-54, -68), (-55, -71), (-48, -75), (-38, -73), (-24, -71), (-18, -71), (-12, -77), (-5, -81), (2, -79), (8, -77)],
        [(58.8, -5.5), (58.6, -2.5), (55.5, -1.5), (52.5, 1.8), (50.2, -0.5), (50.0, -5.5), (52.0, -5.2), (54.5, -3.5), (55.5, -5.8), (54.8, -8.5), (52.0, -10.0), (51.8, -6.5), (55.2, -6.2)],
        [(66.2, -23.5), (66.2, -14.5), (63.8, -14.5), (63.5, -22.5)],
        [(71, 26), (70, 19), (66, 12), (62, 5), (58, 6), (59, 11), (56, 13), (58, 18), (64, 21), (66, 25), (60, 22), (60, 28), (58, 22), (54, 19), (54, 12), (55, 8), (53, 5), (51, 2), (48, -4), (44, -1), (43, -9), (37, -9), (36, -5), (40, 0), (43, 3), (44, 8), (41, 13), (38, 16), (40, 18), (45, 13), (44, 15), (40, 20), (37, 23), (40, 24), (41, 29), (44, 29), (47, 35), (55, 38), (66, 40), (69, 34)],
        [(36, -6), (37, 10), (33, 12), (32, 25), (31, 32), (26, 35), (18, 38), (12, 44), (11, 51), (4, 48), (-2, 41), (-11, 40), (-18, 36), (-26, 33), (-34, 25), (-35, 19), (-29, 16), (-18, 12), (-6, 12), (3, 9), (6, 3), (5, -4), (5, -9), (10, -15), (15, -17), (21, -17), (28, -13), (34, -7)],
        [(-12, 49), (-16, 50), (-25, 47), (-25, 44), (-16, 44)],
        [(42, 27), (37, 27), (36, 36), (31, 35), (26, 36), (13, 44), (16, 53), (22, 60), (26, 56), (30, 49), (25, 62), (24, 68), (20, 72), (8, 77), (10, 80), (16, 81), (22, 88), (20, 93), (15, 97), (7, 100), (1, 104), (6, 103), (13, 101), (10, 106), (16, 108), (21, 107), (22, 114), (25, 120), (31, 122), (35, 120), (39, 122), (35, 127), (35, 129), (40, 128), (44, 136), (53, 141), (60, 150), (54, 157), (61, 164), (66, 178), (70, 176), (72, 142), (74, 110), (73, 82), (71, 65), (68, 45), (55, 38), (47, 38), (42, 41), (42, 33)],
        [(45.0, 141.5), (43.5, 145.5), (41.5, 141.0), (39.0, 142.0), (35.5, 140.8), (33.5, 135.5), (31.2, 130.5), (33.5, 129.5), (35.5, 134.0), (37.5, 137.0), (41.0, 140.0), (43.5, 140.5)],
        [(25.2, 121.5), (22.0, 121.0), (22.2, 120.2), (25.0, 120.8)],
        [(18.5, 121.0), (16.0, 122.5), (12.0, 125.5), (7.0, 126.2), (7.0, 122.5), (13.5, 120.5)],
        [(5.5, 95.5), (1.0, 102.5), (-6.0, 106.0), (-8.5, 115.0), (-8.0, 111.0), (-6.0, 104.0), (2.0, 97.5)],
        [(6.5, 116.5), (4.5, 119.0), (-3.5, 116.5), (-3.0, 110.5), (2.0, 109.5)],
        [(-1.0, 131.0), (-3.0, 141.0), (-9.5, 150.0), (-9.0, 141.0), (-4.0, 132.0)],
        [(-12, 131), (-12, 136), (-15, 136), (-11, 142), (-16, 146), (-24, 152), (-28, 153.5), (-34, 151.5), (-38, 148), (-39, 144), (-36, 138), (-32, 132), (-34, 122), (-35, 115), (-27, 113.5), (-21, 115), (-16, 123), (-14, 128)],
        [(-34.5, 173.0), (-37.5, 178.5), (-41.5, 175.5), (-43.5, 173.0), (-46.5, 169.5), (-46.5, 166.5), (-42.0, 171.0), (-39.0, 174.0), (-35.5, 172.5)]
    ]
}
