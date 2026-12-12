// Copyright (c) 2026 Fancy (zyfzsi) <https://github.com/zyfzsi/NinebotDash>
// Modified 2026-12-11 as an independent hot-load theme using the Ride Map layout.
// SPDX-License-Identifier: GPL-3.0-only
// See LICENSE and NOTICE for the terms and upstream attribution.

// @ninebot-theme
// id: ride_map_near
// name: 全屏骑行地图 · 近景
// shortTag: MAP
// version: 1.2.12
// subtitle: 全屏街道地图、路口指引与行程摘要
// entry: drawRideMapTheme
// tags: navigation, minimal
// appearance: light
// reactive: true
// navigation: true
// mapBackdrop: true
// fullScreenMap: true

// 路口放大程度与停车状态跨帧保留，转向提示和路线始终读取当前帧。
var rideMapTurnFocus = 0.0
var rideMapStopped = true

// 把屏幕投回未旋转的瓦片，分别检查四边。底图够大时保留原有街道细节。
private func rideMapCoverScale(w: Double, h: Double, x: Double, y: Double, heading: Double, nav: NavigationHUDState) -> Double {
    let rad = heading * DASH_PI / 180.0
    let c = dCos(rad)
    let s = dSin(rad)
    let midX = (w / 2.0 - x) * c - (h / 2.0 - y) * s
    let midY = (w / 2.0 - x) * s + (h / 2.0 - y) * c
    let spanX = (w * dAbs(c) + h * dAbs(s)) / 2.0
    let spanY = (w * dAbs(s) + h * dAbs(c)) / 2.0
    let half = dMax(256.0, nav.mapBackdropTilePx) / 2.0
    let fitX = dMax((spanX - midX) / dMax(1.0, half + nav.mapBackdropOffsetX), (spanX + midX) / dMax(1.0, half - nav.mapBackdropOffsetX))
    let fitY = dMax((spanY - midY) / dMax(1.0, half + nav.mapBackdropOffsetY), (spanY + midY) / dMax(1.0, half - nav.mapBackdropOffsetY))
    return dMax(fitX, fitY) / dMax(0.35, nav.mapBackdropScale)
}

private func drawRideMapRoute(
    canvas: DashCanvas,
    points: [NavigationMapPoint],
    x: Double,
    y: Double,
    mapScale: Double,
    width: Double,
    color: DashColor,
    showDirection: Bool,
    showDeparture: Bool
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
    canvas.strokePath(path: line, color: rgba(255.0, 255.0, 255.0), lineWidth: width * 1.45, cap: DashLineCap.round, join: DashLineJoin.round)
    if showDirection {
        canvas.strokePath(path: line, color: rgba(24.0, 72.0, 150.0), lineWidth: width * 1.19, cap: DashLineCap.round, join: DashLineJoin.round)
    }
    canvas.strokePath(path: line, color: color, lineWidth: width, cap: DashLineCap.round, join: DashLineJoin.round)
    if !showDirection { return }

    // 箭头间距按屏幕像素累计；同一段路上采样点再密也不会挤满箭头。
    let spacing = width * 9.0
    var next = spacing * 0.5
    var firstCue = showDeparture
    var last = points[0]
    let arrows = DashPath()
    for point in points {
        let dx = (point.x - last.x) * mapScale
        let dy = (point.y - last.y) * mapScale
        let ax = dAbs(dx)
        let ay = dAbs(dy)
        // 仅用于箭头间距和朝向。折线和转向点仍使用引擎的精确投影。
        let length = dMax(ax, ay) + 0.414 * dMin(ax, ay)
        if length > 0.0 {
            let ux = dx / length
            let uy = dy / length
            var pos = next
            var marks = 0
            while pos <= length && marks < 32 {
                let px = x + last.x * mapScale + ux * pos
                let py = y + last.y * mapScale + uy * pos
                // 停车时把路线上的第一枚方向箭头放大，沿实际折线定位，避免把出发方向当成手机朝向。
                let q = width * (firstCue ? 0.62 : 0.31)
                if firstCue {
                    canvas.fillCircle(cx: px, cy: py, radius: width * 1.45, color: rgba(255.0, 255.0, 255.0))
                    canvas.fillCircle(cx: px, cy: py, radius: width * 1.2, color: rgba(0.0, 83.0, 201.0))
                    firstCue = false
                }
                arrows.moveTo(px - (ux + uy) * q, py + (ux - uy) * q)
                arrows.lineTo(px + ux * q, py + uy * q)
                arrows.lineTo(px + (uy - ux) * q, py - (uy + ux) * q)
                pos += spacing
                marks += 1
            }
            next = spacing - dRem(length + spacing - next, spacing)
        }
        last = point
    }
    canvas.strokePath(path: arrows, color: rgba(255.0, 255.0, 255.0, 0.90), lineWidth: width * 0.24, cap: DashLineCap.round, join: DashLineJoin.round)
}

// 引擎用同一投影给出转向点和有序路线。只认吻合且唯一的顶点，不猜邻近岔口。
private func drawRideMapExit(canvas: DashCanvas, nav: NavigationHUDState, x: Double, y: Double, mapScale: Double, scale: Double) {
    let points = nav.upcomingPoints
    if points.count < 2 || nav.mapScaleMetersPerPx <= 0.0 { return }
    var start = -1
    var i = 0
    while i + 1 < points.count {
        let p = points[i]
        let q = points[i + 1]
        if p.x == nav.nextTurnX && p.y == nav.nextTurnY && (p.x != q.x || p.y != q.y) {
            if start >= 0 { return }
            start = i
        }
        i += 1
    }
    if start < 0 { return }

    let line = DashPath()
    line.moveTo(x + nav.nextTurnX * mapScale, y + nav.nextTurnY * mapScale)
    let firstX = points[start + 1].x - nav.nextTurnX
    let firstY = points[start + 1].y - nav.nextTurnY
    let extent = dMin(30.0 / nav.mapScaleMetersPerPx, 56.0 * scale / mapScale)
    var left = extent
    let chevron = DashPath()
    var marked = false
    i = start
    while i + 1 < points.count && left > 0.0 {
        let p = points[i]
        let q = points[i + 1]
        let dx = q.x - p.x
        let dy = q.y - p.y
        i += 1
        let length = dMax(dAbs(dx), dAbs(dy)) + 0.414 * dMin(dAbs(dx), dAbs(dy))
        if length == 0.0 { continue }
        // 相对出口方向偏折约 30 度即收笔，连续转弯不会把下一条支路一起涂亮。
        let along = firstX * dx + firstY * dy
        if along <= 0.0 || dAbs(firstX * dy - firstY * dx) > 0.577 * along { break }
        let part = dMin(1.0, left / length)
        line.lineTo(x + (p.x + dx * part) * mapScale, y + (p.y + dy * part) * mapScale)
        // 方向箭头落在实际出口折线上。出口太短时只画高亮，避免指向下一条路。
        let tip = left - extent * 0.18
        if tip > 0.0 && tip <= length && extent * mapScale >= 23.0 * scale {
            let ux = dx / length
            let uy = dy / length
            let cx = x + (p.x + ux * tip) * mapScale
            let cy = y + (p.y + uy * tip) * mapScale
            let q = 3.0 * scale
            chevron.moveTo(cx - (ux + uy) * q, cy + (ux - uy) * q)
            chevron.lineTo(cx, cy)
            chevron.lineTo(cx + (uy - ux) * q, cy - (uy + ux) * q)
            marked = true
        }
        left -= length
    }
    let white = rgba(255.0, 255.0, 255.0)
    canvas.strokePath(path: line, color: white, lineWidth: 15.0 * scale, cap: DashLineCap.round, join: DashLineJoin.round)
    canvas.strokePath(path: line, color: rgba(231.0, 104.0, 0.0), lineWidth: 11.0 * scale, cap: DashLineCap.round, join: DashLineJoin.round)
    if marked {
        canvas.strokePath(path: chevron, color: white, lineWidth: 2.2 * scale, cap: DashLineCap.round, join: DashLineJoin.round)
    }
}

func drawRideMapTheme(
    canvas: DashCanvas,
    powerFX: PowerFXState,
    reactiveFX: ReactiveThemeState,
    snapshot: TelemetrySnapshot
) {
    let ctx = beginReactiveThemeFrame(themeKey: "ride_map_near", canvas: canvas, state: reactiveFX, powerFX: powerFX, s: snapshot)
    let stage = resolveResponsiveStage(ctx: ctx, policy: UpperLayoutPolicy.expandHeroWhenNoNav)
    let work = stage.workRect
    let w = ctx.screen.width
    let h = ctx.screen.height
    let portrait = w < h
    let scale = dMin(dMin(w, h) / 480.0, dMax(w, h) / 848.0)
    let routeBlue = rgba(31.0, 127.0, 246.0)
    let guideGreen = rgba(0.0, 111.0, 83.0)
    let turnAmber = rgba(175.0, 86.0, 0.0)
    let ink = rgba(21.0, 37.0, 30.0)
    let muted = rgba(65.0, 86.0, 73.0)
    let surface = rgba(255.0, 255.0, 255.0, 0.98)
    let edge = rgba(209.0, 220.0, 215.0)
    let nav = snapshot.navigation ?? NavigationHUDState()
    let mirror = ctx.screen.floatingAnchor == KeepoutAnchor.topLeft
    var riderX = work.minX + work.width * (portrait ? 0.50 : (mirror ? 0.48 : 0.52))
    let guiding = nav.status == NavigationStatus.navigating
    // 等灯时的小幅速度波动不应让圆点和车标来回切换。
    if snapshot.speedKmh <= 1.0 {
        rideMapStopped = true
    } else if snapshot.speedKmh >= 3.0 {
        rideMapStopped = false
    }
    let lookAhead = (guiding || nav.status == NavigationStatus.rerouting) && !nav.isNorthUp && !portrait
    var riderY = work.minY + work.height * (portrait ? 0.63 : (lookAhead ? 0.68 : 0.58))

    // 地图、路线和车标共用同一个锚点。全屏瓦片由 NinebotDash 高德导航提供。
    canvas.fillRect(rect: DashRect(x: 0.0, y: 0.0, width: w, height: h), color: rgba(233.0, 239.0, 228.0))
    let mapHeading = nav.isNorthUp ? 0.0 : nav.mapHeadingDeg
    // 引擎在缺少路名时回填终点名，地图标签和转向卡须一起过滤。
    let hasRoad = nav.maneuver != NavigationManeuver.arrive && nav.nextRoadName != "" && nav.nextRoadName != nav.destinationName
    var approach = 0.0
    let turning = nav.maneuver != NavigationManeuver.straight && nav.maneuver != NavigationManeuver.arrive && nav.maneuver != NavigationManeuver.unknown
    if guiding && turning && nav.hasNextTurnPoint && nav.nextTurnDistanceMeters >= 0.0 {
        approach = smoothstep(dClamp((110.0 - nav.nextTurnDistanceMeters) / 85.0, 0.0, 1.0))
    }
    // 过弯时逐步退出特写。紧接另一个转弯时，直接接上下一段所需的倍率。
    if guiding && reactiveFX.dt > 0.0 {
        rideMapTurnFocus = dMax(approach, rideMapTurnFocus - reactiveFX.dt / 0.75)
    } else {
        rideMapTurnFocus = approach
    }
    let turnZoom = 1.0 + 0.28 * rideMapTurnFocus
    // 近景基础倍率，路口放大在此基础上叠加。
    let presetZoom = 1.8
    var mapScale = scale * turnZoom * presetZoom
    if nav.hasMapBackdrop {
        // 瓦片有富余时按原图像素计算基础倍率，旋转后仍要覆盖屏幕四角。
        let tileScale = dMax(0.35, nav.mapBackdropScale)
        let base = dMin(scale, 1.0 / tileScale)
        let tileSize = dMax(256.0, nav.mapBackdropTilePx)
        var fit = rideMapCoverScale(w: w, h: h, x: riderX, y: riderY, heading: mapHeading, nav: nav)
        if !portrait && fit > base {
            // 车标靠近瓦片边界时，少量平移整张地图，比把所有路名放大到铺满四角更清楚。
            let rad = mapHeading * DASH_PI / 180.0
            let c = dCos(rad)
            let s = dSin(rad)
            let least = dMax(w * dAbs(c) + h * dAbs(s), w * dAbs(s) + h * dAbs(c)) / tileSize
            let offsetX = w * 0.5 + least * (nav.mapBackdropOffsetX * c + nav.mapBackdropOffsetY * s) - riderX
            let offsetY = h * 0.5 + least * (nav.mapBackdropOffsetY * c - nav.mapBackdropOffsetX * s) - riderY
            // 只在需要明显放大瓦片时多借一点屏幕空间，保证车标仍在中央区域。
            let room = 0.06 + 0.06 * dClamp(fit / base - 1.0, 0.0, 1.0)
            let limitX = room * work.width / dMax(1.0, dAbs(offsetX))
            // 横屏跟车时保留前方路口的空间，避免旋转底图把车标推向顶部。
            let limitY = (lookAhead ? 0.05 : room) * work.height / dMax(1.0, dAbs(offsetY))
            let needed = (fit - base) / dMax(0.0001, fit - least / tileScale)
            let move = dClamp(dMin(needed, dMin(limitX, limitY)), 0.0, 1.0)
            riderX += offsetX * move
            riderY += offsetY * move
            fit = rideMapCoverScale(w: w, h: h, x: riderX, y: riderY, heading: mapHeading, nav: nav)
        }
        mapScale = dMax(base, fit) * presetZoom
        // 北向上时，接近一比一且瓦片够大，就将底图按原像素对齐，避免对细字再次插值。
        if !portrait && mapHeading == 0.0 && fit * tileScale < 1.0 && dAbs(mapScale * tileScale - 1.0) < 0.05 {
            let left = riderX - tileSize * 0.5 - nav.mapBackdropOffsetX
            let top = riderY - tileSize * 0.5 - nav.mapBackdropOffsetY
            let snappedLeft = toDouble(roundInt(left))
            let snappedTop = toDouble(roundInt(top))
            if snappedLeft <= 0.0 && snappedTop <= 0.0 && snappedLeft + tileSize >= w && snappedTop + tileSize >= h {
                riderX += snappedLeft - left
                riderY += snappedTop - top
                mapScale = 1.0 / tileScale
            }
        }
        // 先确定能覆盖屏幕的常规视野，再放大路口；横屏铺满所需的倍率不会吞掉这次变化。
        mapScale *= turnZoom
        let size = tileSize * tileScale * mapScale
        canvas.drawImage(
            name: "__nav_map_backdrop",
            cx: riderX, cy: riderY, width: size, height: size,
            anchorX: 0.5 + nav.mapBackdropOffsetX / tileSize,
            anchorY: 0.5 + nav.mapBackdropOffsetY / tileSize,
            rotationDeg: -mapHeading
        )
    }

    if guiding || nav.status == NavigationStatus.arrived {
        // 靠近路口和终点时给出口高亮、终点标记留出空间。
        let nearTurn = turning && nav.hasNextTurnPoint && dMax(dAbs(nav.nextTurnX), dAbs(nav.nextTurnY)) * mapScale < 65.0 * scale
        let nearEnd = nav.remainingDistanceMeters * mapScale <= 65.0 * scale * nav.mapScaleMetersPerPx
        let departure = guiding && rideMapStopped && snapshot.hasGPSFix && !nearTurn && !nearEnd
        drawRideMapRoute(canvas: canvas, points: nav.passedPoints, x: riderX, y: riderY, mapScale: mapScale, width: 4.0 * scale, color: rgba(129.0, 141.0, 151.0), showDirection: false, showDeparture: false)
        drawRideMapRoute(canvas: canvas, points: nav.upcomingPoints, x: riderX, y: riderY, mapScale: mapScale, width: 9.0 * scale, color: routeBlue, showDirection: true, showDeparture: departure)
        if nav.hasNextTurnPoint && guiding && turning {
            if approach > 0.0 {
                drawRideMapExit(canvas: canvas, nav: nav, x: riderX, y: riderY, mapScale: mapScale, scale: scale)
            }
            let tx = riderX + nav.nextTurnX * mapScale
            let ty = riderY + nav.nextTurnY * mapScale
            // 白边和空心圆让转向点在蓝色路线、深浅底图上都能辨认。
            if dMax(dAbs(tx - riderX), dAbs(ty - riderY)) > 25.0 * scale {
                canvas.fillCircle(cx: tx, cy: ty, radius: 9.0 * scale, color: surface)
                canvas.fillCircle(cx: tx, cy: ty, radius: 7.5 * scale, color: turnAmber)
                canvas.fillCircle(cx: tx, cy: ty, radius: 3.5 * scale, color: surface)
            }
            if hasRoad {
                let road = truncateLabel(nav.nextRoadName, 10)
                let roadSize = (18.0 + 5.0 * approach) * scale
                let half = (toDouble(strLen(road)) * roadSize + 8.0 * scale) * 0.5
                // 给转向点旁的道路名使用原生文字描边，避开仪表卡、车标和屏幕边缘。
                let labelY = ty - (17.0 + 4.0 * approach) * scale
                if tx - half > work.minX && tx + half < work.maxX && labelY > work.minY + (116.0 + 14.0 * approach) * scale && labelY < work.maxY - 80.0 * scale && (dAbs(tx - riderX) > half + 15.0 * scale || dAbs(labelY - riderY) > 24.0 * scale) {
                    canvas.save()
                    canvas.clipOutKeepouts()
                    canvas.drawText(text: road, x: tx, y: labelY, size: roadSize, weight: DashFontWeight.bold, color: ink, align: DashTextAlign.center, strokeColor: surface, strokeWidthPercent: -16.0)
                    canvas.restore()
                }
            }
        }
        if guiding && nav.hasDestPoint {
            let ex = riderX + nav.destX * mapScale
            let ey = riderY + nav.destY * mapScale
            let red = rgba(185.0, 56.0, 56.0)
            canvas.drawLine(x1: ex, y1: ey, x2: ex, y2: ey - 10.0 * scale, color: red, width: 2.5 * scale)
            canvas.fillCircle(cx: ex, cy: ey - 15.0 * scale, radius: 10.0 * scale, color: surface)
            canvas.fillCircle(cx: ex, cy: ey - 15.0 * scale, radius: 8.0 * scale, color: red)
            canvas.drawText(text: "终", x: ex, y: ey - 15.0 * scale, size: 11.0 * scale, weight: DashFontWeight.bold, color: surface, align: DashTextAlign.center)
        }
    }

    let riderBlue = rgba(0.0, 79.0, 213.0)
    canvas.fillCircle(cx: riderX, cy: riderY, radius: 22.0 * scale, color: rgba(30.0, 109.0, 230.0, 0.17))
    if rideMapStopped {
        canvas.fillCircle(cx: riderX, cy: riderY, radius: 13.0 * scale, color: surface)
        canvas.fillCircle(cx: riderX, cy: riderY, radius: 10.0 * scale, color: riderBlue)
    } else {
        // 安卓定位在移动时提供行进方向。先让车标响应，底图与路线仍共用导航引擎的平滑朝向。
        var arrowDegrees = nav.isNorthUp ? nav.riderHeadingDeg : 0.0
        let movingFix = snapshot.hasGPSFix && snapshot.speedKmh >= 4.32 && snapshot.gpsAccuracyMeters >= 0.0 && snapshot.gpsAccuracyMeters <= 35.0
        if movingFix && !snapshot.isSimulated && !nav.isDemoRoute && snapshot.headingDegrees >= 0.0 && snapshot.headingDegrees < 360.0 {
            // 北向朝上时 mapHeading 为零。车头朝上时，随底图追上车头，夹角自然回到零。
            arrowDegrees = snapshot.headingDegrees - mapHeading
        }
        let heading = arrowDegrees * DASH_PI / 180.0
        let dx = dSin(heading)
        let dy = -dCos(heading)
        let arrow = DashPath()
        arrow.moveTo(riderX + dx * 16.0 * scale, riderY + dy * 16.0 * scale)
        arrow.lineTo(riderX + (-dx * 10.0 - dy * 11.0) * scale, riderY + (-dy * 10.0 + dx * 11.0) * scale)
        arrow.lineTo(riderX - dx * 5.0 * scale, riderY - dy * 5.0 * scale)
        arrow.lineTo(riderX + (-dx * 10.0 + dy * 11.0) * scale, riderY + (-dy * 10.0 - dx * 11.0) * scale)
        arrow.close()
        canvas.strokePath(path: arrow, color: surface, lineWidth: 5.5 * scale, cap: DashLineCap.round, join: DashLineJoin.round)
        canvas.fillPath(path: arrow, color: riderBlue)
    }

    // 仪表层避开原车状态栏与弹窗，地图则铺满整块屏幕。
    canvas.save()
    canvas.clipOutKeepouts()
    let pad = 12.0 * scale
    let keepout = ctx.screen.floatingKeepout ?? DashRect(x: 0.0, y: 0.0, width: 0.0, height: 0.0)
    let speedY = mirror ? dMax(work.minY, keepout.maxY) + pad : work.minY + pad
    let speed = DashRect(x: work.minX + pad, y: speedY, width: 96.0 * scale, height: 80.0 * scale)
    canvas.drawSolidCard(rect: speed, fill: surface, stroke: edge, radius: 13.0 * scale)
    canvas.drawText(text: dashboardSpeedText(snapshot), x: speed.midX, y: speed.minY + 31.0 * scale, size: 44.0 * scale, weight: DashFontWeight.heavy, color: ink, align: DashTextAlign.center, monoDigits: true)
    canvas.drawText(text: "km/h", x: speed.midX, y: speed.minY + 63.0 * scale, size: 16.0 * scale, weight: DashFontWeight.semibold, color: muted, align: DashTextAlign.center)
    let guideW = dMin(work.maxX - speed.maxX - 2.0 * pad, 318.0 * scale)
    let guideX = mirror ? work.maxX - pad - guideW : speed.maxX + pad
    let hasGuide = nav.status != NavigationStatus.idle
    if hasGuide {
        // 指引文字只能说明导航提到了某个地标，不能用转向点冒充设施坐标。
        var landmarks = ""
        if guiding && nav.maneuver != NavigationManeuver.arrive {
            let mentionsDestination = nav.destinationName != "" && nav.instructionText.contains(nav.destinationName)
            let words = (mentionsDestination ? "" : nav.instructionText) + " " + (hasRoad ? nav.nextRoadName : "")
            if words.contains("红绿灯") || words.contains("信号灯") {
                landmarks = "红绿灯"
            }
            if words.contains("地铁") {
                landmarks = landmarks == "" ? "地铁" : landmarks + " · 地铁"
            }
        }
        let guide = DashRect(x: guideX, y: work.minY + pad, width: guideW, height: (landmarks == "" ? 80.0 : 103.0) * scale)
        let white = rgba(255.0, 255.0, 255.0)
        canvas.drawSolidCard(rect: guide, fill: guiding ? guideGreen : surface, stroke: guiding ? guideGreen : edge, radius: 13.0 * scale)
        var primary = "正在规划路线"
        var secondary = ""
        var textX = guide.minX + 16.0 * scale
        var primarySize = 26.0 * scale
        if guiding {
            let glyphX = guide.minX + 40.0 * scale
            drawNavTurnGlyph(canvas: canvas, cx: glyphX, cy: guide.minY + 40.0 * scale, scale: (1.9 + 0.35 * approach) * scale, maneuver: nav.maneuver, color: white)
            textX = guide.minX + 81.0 * scale
            primary = navFormatLargeTurnDist(dMax(0.0, nav.nextTurnDistanceMeters))
            primarySize = (29.0 + 3.0 * approach) * scale
            var action = navManeuverActionLabel(nav.maneuver)
            if nav.maneuver == NavigationManeuver.slightLeft { action = "向左前方" }
            if nav.maneuver == NavigationManeuver.slightRight { action = "向右前方" }
            secondary = action
            if nav.maneuver == NavigationManeuver.arrive {
                secondary = nav.destinationName == "" ? "到达终点" : "到达 · " + nav.destinationName
            } else if hasRoad {
                // 常规转弯固定为上行距离和动作、下行路名。长动作放不下时保留在路名前。
                let distanceAction = primary + " " + action
                let fitSize = (guide.maxX - textX - pad) / toDouble(strLen(distanceAction))
                if fitSize >= 23.0 * scale {
                    primary = distanceAction
                    primarySize = dMin(primarySize, fitSize)
                    secondary = nav.nextRoadName
                } else if toDouble(strLen(action + " · " + nav.nextRoadName)) * 22.0 * scale <= guide.maxX - textX - pad {
                    secondary = action + " · " + nav.nextRoadName
                }
            }
        } else if nav.status == NavigationStatus.rerouting {
            primary = "偏航，重新规划中"
        } else if nav.status == NavigationStatus.arrived {
            primary = "已到达目的地"
            secondary = nav.destinationName
        } else if nav.status == NavigationStatus.error {
            primary = "导航暂不可用"
            secondary = nav.instructionText
        }
        let roadTextSize = (20.0 + 2.0 * approach) * scale
        let room = floorInt((guide.maxX - textX - pad) / roadTextSize)
        canvas.drawText(text: primary, x: textX, y: guide.minY + (secondary == "" ? 40.0 : 25.0) * scale, size: primarySize, weight: DashFontWeight.heavy, color: guiding ? white : ink, align: DashTextAlign.left)
        canvas.drawText(text: truncateLabel(secondary, iMax(1, room)), x: textX, y: guide.minY + 59.0 * scale, size: roadTextSize, weight: DashFontWeight.bold, color: guiding ? white : muted, align: DashTextAlign.left)
        if landmarks != "" {
            canvas.drawText(text: "指引提及  " + landmarks, x: textX, y: guide.minY + 87.0 * scale, size: 15.0 * scale, weight: DashFontWeight.semibold, color: white, align: DashTextAlign.left)
        }
    }

    // 转向与行程分开放置，路线中央始终留给街道。巡航时收起转向卡。
    let bottomMirror = ctx.screen.floatingAnchor == KeepoutAnchor.bottomLeft
    let tripW = dMin(work.width - 2.0 * pad, 186.0 * scale)
    let tripX = bottomMirror ? work.maxX - pad - tripW : work.minX + pad
    let tripH = (guiding ? 72.0 : 55.0) * scale
    let trip = DashRect(x: tripX, y: work.maxY - pad - tripH, width: tripW, height: tripH)
    canvas.drawSolidCard(rect: trip, fill: surface, stroke: edge, radius: 13.0 * scale)
    let labelX = trip.minX + pad
    var total = "本次 " + fmt1(snapshot.displayedTripDistanceKm) + " km"
    var detail = nav.isNorthUp ? "北向朝上" : "车头朝上"
    if guiding {
        total = "剩余 " + navFormatRemainingDist(dMax(0.0, nav.remainingDistanceMeters))
        let track = trip.width - 2.0 * pad
        let barY = trip.maxY - 10.0 * scale
        canvas.drawLine(x1: labelX, y1: barY, x2: labelX + track, y2: barY, color: edge, width: 4.0 * scale)
        if nav.routeProgress > 0.0 {
            canvas.drawLine(x1: labelX, y1: barY, x2: labelX + track * dMin(1.0, nav.routeProgress), y2: barY, color: guideGreen, width: 4.0 * scale)
        }
        if nav.remainingDurationSeconds > 0.0 {
            detail = "约 " + navFormatRemainingTime(nav.remainingDurationSeconds)
        }
    }
    if !nav.hasMapBackdrop {
        detail = "等待街道底图"
    }
    if !snapshot.isSimulated && !nav.isDemoRoute {
        if !snapshot.hasGPSFix {
            detail = snapshot.gpsAccuracyMeters > 65.0 ? "GPS 信号弱 · 请到开阔处" : "等待 GPS 定位"
        } else if !nav.hasMapBackdrop {
            detail = "GPS 已定位 · 等待底图"
        } else if nav.status == NavigationStatus.idle {
            detail = "GPS 已定位 · " + detail
        }
    }
    canvas.drawText(text: total, x: labelX, y: trip.minY + 18.0 * scale, size: 20.0 * scale, weight: DashFontWeight.bold, color: ink, align: DashTextAlign.left)
    canvas.drawText(text: detail, x: labelX, y: trip.minY + 41.0 * scale, size: 14.0 * scale, weight: DashFontWeight.semibold, color: muted, align: DashTextAlign.left)
    if nav.hasMapBackdrop && nav.mapScaleMetersPerPx > 0.0 {
        // 米/投影像素还要除以本帧的实际倍率；近景和路口放大时刻度随之变化。
        let mpp = nav.mapScaleMetersPerPx / mapScale
        let maxMeters = 80.0 * scale * mpp
        var meters = 5.0
        let steps = [10.0, 20.0, 50.0, 100.0, 200.0]
        for step in steps {
            if step <= maxMeters { meters = step }
        }
        let width = meters / mpp
        if width <= 80.0 * scale && width + tripW + 3.0 * pad <= work.width {
            let x = bottomMirror ? work.minX + pad : work.maxX - pad - width
            let y = work.maxY - pad - 2.0 * scale
            let ticks = DashPath()
            ticks.moveTo(x, y - 5.0 * scale)
            ticks.lineTo(x, y)
            ticks.lineTo(x + width, y)
            ticks.lineTo(x + width, y - 5.0 * scale)
            canvas.strokePath(path: ticks, color: surface, lineWidth: 4.0 * scale, cap: DashLineCap.round, join: DashLineJoin.round)
            canvas.strokePath(path: ticks, color: ink, lineWidth: 2.0 * scale, cap: DashLineCap.round, join: DashLineJoin.round)
            canvas.drawText(text: fmt0(meters) + " 米", x: x + width * 0.5, y: y - 12.0 * scale, size: 12.0 * scale, weight: DashFontWeight.bold, color: ink, align: DashTextAlign.center, strokeColor: surface, strokeWidthPercent: -16.0)
        }
    }
    canvas.restore()
}
