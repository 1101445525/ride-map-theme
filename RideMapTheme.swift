// Copyright (c) 2026 Fancy (zyfzsi) <https://github.com/zyfzsi/NinebotDash>
// Modified 2026-12-11 as an independent hot-load theme using the Ride Map layout.
// SPDX-License-Identifier: GPL-3.0-only
// See LICENSE and NOTICE for the terms and upstream attribution.

// @ninebot-theme
// id: ride_map
// name: 全屏骑行地图
// shortTag: MAP
// subtitle: 浅色全屏地图与左侧骑行仪表
// entry: drawRideMapTheme
// tags: navigation, minimal
// appearance: light
// reactive: true
// navigation: true
// mapBackdrop: true
// fullScreenMap: true

private func drawRideMapRoute(
    canvas: DashCanvas,
    points: [NavigationMapPoint],
    x: Double,
    y: Double,
    mapScale: Double,
    width: Double,
    color: DashColor
) {
    if points.count < 2 {
        return
    }

    // 导航引擎给出以车标为原点、已经应用朝向的路线坐标。
    let line = DashPath()
    var first = true
    for point in points {
        let px = x + point.x * mapScale
        let py = y + point.y * mapScale
        if first {
            line.moveTo(px, py)
            first = false
        } else {
            line.lineTo(px, py)
        }
    }
    canvas.strokePath(path: line, color: rgba(255.0, 255.0, 248.0), lineWidth: width + 3.0 * mapScale, cap: DashLineCap.round, join: DashLineJoin.round)
    canvas.strokePath(path: line, color: color, lineWidth: width, cap: DashLineCap.round, join: DashLineJoin.round)
}

func drawRideMapTheme(
    canvas: DashCanvas,
    powerFX: PowerFXState,
    reactiveFX: ReactiveThemeState,
    snapshot: TelemetrySnapshot
) {
    let ctx = beginReactiveThemeFrame(themeKey: "ride_map", canvas: canvas, state: reactiveFX, powerFX: powerFX, s: snapshot)
    let stage = resolveResponsiveStage(ctx: ctx, policy: UpperLayoutPolicy.expandHeroWhenNoNav)
    let work = stage.workRect
    let w = ctx.screen.width
    let h = ctx.screen.height
    let scale = dMin(w / 848.0, h / 480.0)
    let mapScale = 1.48 * dMax(w / 848.0, h / 480.0)
    let accent = rgba(8.0, 100.0, 78.0)
    let ink = rgba(21.0, 37.0, 30.0)
    let muted = rgba(65.0, 86.0, 73.0)
    let surface = rgba(252.0, 253.0, 249.0, 0.96)
    let nav = snapshot.navigation ?? NavigationHUDState()
    let riderX = work.minX + work.width * 0.60
    let riderY = work.minY + work.height * 0.63

    // 地图、路线和车标共用同一个锚点。全屏瓦片由 NinebotDash 高德导航提供。
    canvas.fillRect(rect: DashRect(x: 0.0, y: 0.0, width: w, height: h), color: rgba(233.0, 239.0, 228.0))
    let mapHeading = nav.isNorthUp ? 0.0 : nav.mapHeadingDeg
    if nav.hasMapBackdrop {
        let tileSize = dMax(256.0, nav.mapBackdropTilePx)
        let size = tileSize * dMax(0.35, nav.mapBackdropScale) * mapScale
        canvas.drawImage(
            name: "__nav_map_backdrop",
            cx: riderX, cy: riderY, width: size, height: size,
            anchorX: 0.5 + nav.mapBackdropOffsetX / tileSize,
            anchorY: 0.5 + nav.mapBackdropOffsetY / tileSize,
            rotationDeg: -mapHeading
        )
    }

    drawRideMapRoute(canvas: canvas, points: nav.passedPoints, x: riderX, y: riderY, mapScale: mapScale, width: 4.0 * scale, color: rgba(129.0, 157.0, 146.0))
    drawRideMapRoute(canvas: canvas, points: nav.upcomingPoints, x: riderX, y: riderY, mapScale: mapScale, width: 6.0 * scale, color: accent)

    // 北向模式旋转车标；车头朝上时由底图旋转，车标保持向前。
    let heading = (nav.isNorthUp ? nav.riderHeadingDeg : 0.0) * DASH_PI / 180.0
    let dx = dSin(heading)
    let dy = -dCos(heading)
    let arrow = DashPath()
    arrow.moveTo(riderX + dx * 11.0 * scale, riderY + dy * 11.0 * scale)
    arrow.lineTo(riderX + (-dx * 7.0 - dy * 7.0) * scale, riderY + (-dy * 7.0 + dx * 7.0) * scale)
    arrow.lineTo(riderX - dx * 3.0 * scale, riderY - dy * 3.0 * scale)
    arrow.lineTo(riderX + (-dx * 7.0 + dy * 7.0) * scale, riderY + (-dy * 7.0 - dx * 7.0) * scale)
    arrow.close()
    canvas.fillCircle(cx: riderX, cy: riderY, radius: 22.0 * scale, color: withAlpha(accent, 0.19))
    canvas.fillCircle(cx: riderX, cy: riderY, radius: 17.0 * scale, color: rgba(255.0, 255.0, 252.0))
    canvas.fillPath(path: arrow, color: accent)

    // 仪表层避开原车状态栏与弹窗，地图则铺满整块屏幕。
    canvas.save()
    canvas.clipOutKeepouts()
    let hud = DashRect(x: work.minX + 14.0 * scale, y: work.minY + 12.0 * scale, width: dMin(work.width * 0.34, 242.0 * scale), height: dMin(work.height - 26.0 * scale, 249.0 * scale))
    let inset = hud.minX + 15.0 * scale
    canvas.drawSolidCard(rect: hud, fill: surface, stroke: rgba(212.0, 228.0, 218.0), radius: 19.0 * scale)
    canvas.drawText(text: "骑行地图", x: inset, y: hud.minY + 29.0 * scale, size: 18.0 * scale, weight: DashFontWeight.bold, color: ink, align: DashTextAlign.left)
    canvas.drawText(text: ctx.signals.isNavActive ? "路线导航" : "骑行巡航", x: inset, y: hud.minY + 52.0 * scale, size: 13.0 * scale, weight: DashFontWeight.semibold, color: accent, align: DashTextAlign.left)
    canvas.drawText(text: dashboardSpeedText(snapshot), x: inset, y: hud.minY + 121.0 * scale, size: 72.0 * scale, weight: DashFontWeight.heavy, color: ink, align: DashTextAlign.left, monoDigits: true)
    canvas.drawText(text: "km/h", x: hud.maxX - 15.0 * scale, y: hud.minY + 112.0 * scale, size: 15.0 * scale, weight: DashFontWeight.semibold, color: muted, align: DashTextAlign.right)

    let guide = DashRect(x: inset, y: hud.minY + 142.0 * scale, width: hud.width - 30.0 * scale, height: 58.0 * scale)
    canvas.drawSolidCard(rect: guide, fill: rgba(231.0, 242.0, 233.0), stroke: rgba(231.0, 242.0, 233.0), radius: 11.0 * scale)
    let guideX = guide.minX + 10.0 * scale
    let guideText: String
    let detailText: String
    let tripText: String
    if ctx.signals.isNavActive {
        guideText = nav.status == NavigationStatus.arrived ? "到达目的地" : fmt0(dMax(0.0, nav.nextTurnDistanceMeters)) + " m"
        detailText = navManeuverActionLabel(nav.maneuver)
        tripText = "剩余 " + fmt1(dMax(0.0, nav.remainingDistanceMeters) / 1000.0) + " km"
    } else {
        guideText = nav.hasMapBackdrop ? "街道地图" : "等待街道底图"
        detailText = nav.isNorthUp ? "北向朝上" : "车头朝上"
        tripText = "本次 " + fmt1(snapshot.displayedTripDistanceKm) + " km"
    }
    canvas.drawText(text: guideText, x: guideX, y: guide.minY + 25.0 * scale, size: 16.0 * scale, weight: DashFontWeight.bold, color: ink, align: DashTextAlign.left)
    canvas.drawText(text: detailText, x: guideX, y: guide.minY + 45.0 * scale, size: 13.0 * scale, weight: DashFontWeight.semibold, color: muted, align: DashTextAlign.left)
    canvas.drawText(text: tripText, x: inset, y: hud.minY + 229.0 * scale, size: 15.0 * scale, weight: DashFontWeight.semibold, color: accent, align: DashTextAlign.left)
    canvas.restore()
}
