// Copyright (c) 2026 Fancy (zyfzsi) <https://github.com/zyfzsi/NinebotDash>
// Modified 2026-12-12 as an independent hot-load theme using the Ride Map layout.
// SPDX-License-Identifier: GPL-3.0-only
// See LICENSE and NOTICE for the terms and upstream attribution.

// @ninebot-theme
// id: ride_map_near
// name: 全屏骑行地图 · 近景
// shortTag: MAP
// version: 1.2.20
// subtitle: 全屏街道地图、路口指引与行程摘要
// entry: drawRideMapTheme
// tags: navigation, minimal
// appearance: light
// reactive: true
// navigation: true
// mapBackdrop: true
// fullScreenMap: true

// Flux 每帧复制全局值。用主题实例自己的对象保留平滑状态，不缓存路线和指引。
private class RideMapViewState {
    var cruiseZoom: Double = 1.8
    var coverZoom: Double = 0.0
    var tileMetersPerPixel: Double = 0.0
    var turnFocus: Double = 0.0
    var stopped: Bool = true
    var seenHeading: Bool = false
    var weakFix: Bool = false
    var recoveryTime: Double = 0.0
    var driftTime: Double = 0.0
    var sinceProgress: Double = 0.0
    var entryHeading: Double = -1.0
    var turnExcess: Double = 0.0
    var skipAt: Double = -1.0
    var skippedTurn: Bool = false
    var lastRemaining: Double = -1.0
    var backwardMeters: Double = 0.0
}
private let rideView = RideMapViewState()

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

// 用同一段的实际长度定位箭头和计算弯距。两次迭代消除估算值随地图旋转产生的偏差。
private func rideMapLength(dx: Double, dy: Double) -> Double {
    let estimate = dMax(dAbs(dx), dAbs(dy)) + 0.414 * dMin(dAbs(dx), dAbs(dy))
    if estimate == 0.0 { return 0.0 }
    let squared = dx * dx + dy * dy
    let length = 0.5 * (estimate + squared / estimate)
    return 0.5 * (length + squared / length)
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
    let outline = rgba(255.0, 255.0, 255.0)
    canvas.strokePath(path: line, color: outline, lineWidth: width * 1.45, cap: DashLineCap.round, join: DashLineJoin.round)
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
        let length = rideMapLength(dx: dx, dy: dy)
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

// 主题只收到本次转向和前方折线。只预告出口后 12～120 米内的明显弯道。
// 屏幕 Y 轴向下，叉积为正表示右弯，负为左弯。返回带方向的米数，0 表示不确定。
private func rideMapFollowingBend(points: [NavigationMapPoint], start: Int, mpp: Double, offset: Double) -> Double {
    var ux = points[start + 1].x - points[start].x
    var uy = points[start + 1].y - points[start].y
    var traveled = offset
    var bend = 0.0
    var i = start
    while i + 1 < points.count {
        let dx = points[i + 1].x - points[i].x
        let dy = points[i + 1].y - points[i].y
        i += 1
        let meters = rideMapLength(dx: dx, dy: dy) * mpp
        if meters == 0.0 { continue }
        let along = ux * dx + uy * dy
        let cross = ux * dy - uy * dx
        if along <= 0.0 || dAbs(cross) > 0.466 * along {
            // 只接受约 55～125 度的折角。缓弯、掉头、过短的折返都不推断方向。
            if bend != 0.0 || roundInt(traveled) < 12 { return 0.0 }
            // 一段短斜边可能把直角分成两个同向折角。只在下一段已转足角度时合并。
            if meters <= 24.0 && i + 1 < points.count {
                let nx = points[i + 1].x - points[i].x
                let ny = points[i + 1].y - points[i].y
                let turn = ux * ny - uy * nx
                let nextCross = dx * ny - dy * nx
                let nextAlong = dx * nx + dy * ny
                let sameSide = cross * nextCross > 0.0 && cross * turn > 0.0
                let sharpEnough = nextAlong > 0.0 && dAbs(nextCross) > 0.466 * nextAlong
                // 转弯点被精简后，急弯可能看起来像直角，核对下一段实际转过的角度。
                if sameSide && nextAlong > 0.0 && meters < 8.0 && ux * nx + uy * ny < -0.70 * dAbs(turn) { return 0.0 }
                if along > 0.0 && sameSide && dAbs(ux * nx + uy * ny) <= 0.70 * dAbs(turn) {
                    // 两边延长线交点距上一顶点很近时，补上安卓可能简化的最后一小段。
                    let missing = rideMapLength(dx: ux, dy: uy) * (nextCross / turn)
                    if missing < 2.45 {
                        traveled += missing * mpp
                        if roundInt(traveled) > 120 { return 0.0 }
                    }
                    if sharpEnough { continue }
                }
            }
            if dAbs(along) > 0.70 * dAbs(cross) { return 0.0 }
            bend = cross > 0.0 ? traveled : -traveled
            ux = dx
            uy = dy
            traveled = 0.0
        }
        traveled += meters
        // 转弯后的走向也要能持续至少 12 米，排除定位噪点及极短的岔线。
        if bend != 0.0 && roundInt(traveled) >= 12 { return bend }
        if roundInt(traveled) > 120 { break }
    }
    return 0.0
}

// 验证两个同向小折角。两条夹边均须向指定侧转，首尾走向接近直角。
private func rideMapCorner(points: [NavigationMapPoint], i: Int, side: Double) -> Bool {
    let ax = points[i].x - points[i - 1].x
    let ay = points[i].y - points[i - 1].y
    let bx = points[i + 1].x - points[i].x
    let by = points[i + 1].y - points[i].y
    let cx = points[i + 2].x - points[i + 1].x
    let cy = points[i + 2].y - points[i + 1].y
    let turn = side * (ax * cy - ay * cx)
    if turn <= 0.0 || dAbs(ax * cx + ay * cy) > 0.70 * turn { return false }
    let sameSide = side * (ax * by - ay * bx) > 0.0 && side * (bx * cy - by * cx) > 0.0
    return sameSide && ax * bx + ay * by >= 0.0 && bx * cx + by * cy >= 0.0
}

// 引擎用同一投影给出转向点和有序路线。仅接受唯一的转向位置。
private func drawRideMapExit(canvas: DashCanvas, nav: NavigationHUDState, x: Double, y: Double, mapScale: Double, scale: Double) -> Double {
    let points = nav.upcomingPoints
    if points.count < 2 || nav.mapScaleMetersPerPx <= 0.0 { return 0.0 }
    // 路线末点没有出边。若它也是本次转向点，出口缺失或路线绕回了同一路口。
    let end = points[points.count - 1]
    if end.x == nav.nextTurnX && end.y == nav.nextTurnY { return 0.0 }
    let side = nav.maneuver == NavigationManeuver.right ? 1.0 : (nav.maneuver == NavigationManeuver.left ? -1.0 : 0.0)
    let right = nav.maneuver == NavigationManeuver.slightRight || nav.maneuver == NavigationManeuver.sharpRight
    let leftTurn = nav.maneuver == NavigationManeuver.slightLeft || nav.maneuver == NavigationManeuver.sharpLeft
    let expected = right ? 1.0 : (leftTurn ? -1.0 : side)
    var lastNear = -1
    var start = -1
    var offset = 0.0
    var i = 0
    while i + 1 < points.count {
        let p = points[i]
        let q = points[i + 1]
        let ax = nav.nextTurnX - p.x
        let ay = nav.nextTurnY - p.y
        // 重复经过同一路口，另一次到达的顶点也可能已被简化。
        if ax * ax + ay * ay >= 6.0 {
            // 稀疏折返路线也可能整段再次穿过同一路口，附近恰好没有顶点。
            if lastNear >= 0 && i > lastNear + 1 && ax * (q.x - nav.nextTurnX) + ay * (q.y - nav.nextTurnY) > 0.0 {
                let dx = q.x - p.x
                let dy = q.y - p.y
                let cross = ax * dy - ay * dx
                if cross * cross < 0.25 * (dx * dx + dy * dy) { return 0.0 }
            }
            i += 1
            continue
        }
        if lastNear >= 0 && i > lastNear + 1 { return 0.0 }
        lastNear = i
        if ax == 0.0 && ay == 0.0 && (p.x != q.x || p.y != q.y) {
            if start >= 0 { return 0.0 }
            start = i
        } else if expected != 0.0 && i > 0 && i + 2 < points.count {
            // 安卓删除距上一点不足 √6 个投影像素的顶点。保留同一蓝线，从第一个确认的出弯点起画。
            let bx = q.x - nav.nextTurnX
            let by = q.y - nav.nextTurnY
            if side == 0.0 {
                // 斜转和急转要与指令同侧，同时要求转向点前后一小段与各自的相邻路线一致。
                let ux = p.x - points[i - 1].x
                let uy = p.y - points[i - 1].y
                let vx = points[i + 2].x - q.x
                let vy = points[i + 2].y - q.y
                let sharp = nav.maneuver == NavigationManeuver.sharpLeft || nav.maneuver == NavigationManeuver.sharpRight
                let along = (sharp ? -1.0 : 1.0) * (ax * bx + ay * by)
                let across = expected * (ax * by - ay * bx)
                let entryOK = dAbs(ux * ay - uy * ax) < 0.364 * (ux * ax + uy * ay)
                let exitOK = dAbs(vx * by - vy * bx) < 0.364 * (vx * bx + vy * by)
                if entryOK && exitOK && across > 0.364 * along && along > 0.364 * across {
                    if start >= 0 { return 0.0 }
                    start = i + 1
                    offset = rideMapLength(dx: bx, dy: by) * nav.mapScaleMetersPerPx
                }
            } else if bx * bx + by * by < 25.0 && side * (ax * by - ay * bx) > 0.0 && rideMapCorner(points: points, i: i, side: side) {
                let incoming = ax * (p.x - points[i - 1].x) + ay * (p.y - points[i - 1].y)
                let outgoing = bx * (points[i + 2].x - q.x) + by * (points[i + 2].y - q.y)
                if incoming <= 0.0 || outgoing <= 0.0 || start >= 0 { return 0.0 }
                start = i + 1
                offset = rideMapLength(dx: bx, dy: by) * nav.mapScaleMetersPerPx
            } else if bx * bx + by * by >= 25.0 && side * (ax * by - ay * bx) > 0.0 {
                // 丢点后下一顶点较远，连接处本身已转足方向，沿保留的折线高亮。
                let ux = p.x - points[i - 1].x
                let uy = p.y - points[i - 1].y
                let turn = side * (ux * by - uy * bx)
                let aligned = ux * ax + uy * ay > 0.0 && dAbs(ux * ay - uy * ax) < 0.364 * (ux * ax + uy * ay)
                if aligned && ((turn > 0.0 && dAbs(ux * bx + uy * by) <= 0.70 * turn) || rideMapCorner(points: points, i: i, side: side)) {
                    if start >= 0 { return 0.0 }
                    start = i
                }
            }
        }
        i += 1
    }
    if start < 0 { return 0.0 }

    let line = DashPath()
    line.moveTo(x + points[start].x * mapScale, y + points[start].y * mapScale)
    var departure = start
    let cornerX = points[start + 1].x - points[start].x
    let cornerY = points[start + 1].y - points[start].y
    // 转向点与顶点重合时也要核对方向。折角不足约 10 度或与指令相反时，不推断出口。
    if offset == 0.0 && start > 0 {
        let ax = points[start].x - points[start - 1].x
        let ay = points[start].y - points[start - 1].y
        if expected != 0.0 && expected * (ax * cornerY - ay * cornerX) <= 0.176 * dAbs(ax * cornerX + ay * cornerY) { return 0.0 }
    }
    let span = rideMapLength(dx: cornerX, dy: cornerY) * nav.mapScaleMetersPerPx
    if offset == 0.0 && side != 0.0 && start > 0 && start + 2 < points.count && span <= 24.0 && rideMapCorner(points: points, i: start, side: side) {
        departure += 1
        offset = span
    }
    let firstX = points[departure + 1].x - points[departure].x
    let firstY = points[departure + 1].y - points[departure].y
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
        let length = rideMapLength(dx: dx, dy: dy)
        if length == 0.0 { continue }
        // 相对出口方向偏折约 30 度即收笔，连续转弯不会把下一条支路一起涂亮。
        let along = firstX * dx + firstY * dy
        if i > departure && (along <= 0.0 || dAbs(firstX * dy - firstY * dx) > 0.577 * along) { break }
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
    if nav.maneuver == NavigationManeuver.uTurn { return 0.0 }
    return rideMapFollowingBend(points: points, start: departure, mpp: nav.mapScaleMetersPerPx, offset: offset)
}

// 只有在行进方向与前方路线相反，并且剩余里程也在增加时，才累计回退距离。
// 使用同一相机坐标系中的行进方向和路线向量，北向朝上和车头朝上均适用。
private func rideMapMovingBack(nav: NavigationHUDState) -> Bool {
    let points = nav.upcomingPoints
    if points.count < 2 { return false }
    let angle = (nav.riderHeadingDeg - (nav.isNorthUp ? 0.0 : nav.mapHeadingDeg)) * DASH_PI / 180.0
    let x = points[1].x - points[0].x
    let y = points[1].y - points[0].y
    let along = x * dSin(angle) - y * dCos(angle)
    return along < 0.0 && 2.0 * along * along > x * x + y * y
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
    let riderX = work.minX + work.width * (portrait ? 0.50 : (mirror ? 0.48 : 0.52))
    // 偏航持续几秒后引擎才重算，这期间仍可能下发上一路口。沿用引擎判定偏航的距离。
    let navigating = nav.status == NavigationStatus.navigating
    let live = !snapshot.isSimulated && !nav.isDemoRoute
    let waitingForFix = live && !snapshot.hasGPSFix
    let offRoute = nav.offRouteMeters > (nav.travelMode == NavigationTravelMode.motorcycle ? 56.25 : 45.0)
    // 安卓仍可能保留 35～65 米的定位，此时引擎不会确认到站或触发偏航重算。
    let accuracy = snapshot.gpsAccuracyMeters
    let tracking = navigating && live && !waitingForFix
    let dt = reactiveFX.dt
    // 精度跨过 35 米立即暂停。恢复到 30 米内直接接续，临界区需稳定一段时间。
    if !tracking || accuracy <= 30.0 || dt <= 0.0 {
        rideView.weakFix = tracking && accuracy > 35.0
        rideView.recoveryTime = 0.0
    } else if accuracy > 35.0 {
        rideView.weakFix = true
        rideView.recoveryTime = 0.0
    } else if rideView.weakFix {
        rideView.recoveryTime += dt
        if rideView.recoveryTime >= 1.5 { rideView.weakFix = false }
    }
    // 错过入口后，引擎可能继续匹配邻近的平行路。只提示核对，不替引擎改线。
    let reliable = tracking && !rideView.weakFix && accuracy >= 0.0 && dt > 0.0
    let moving = reliable && snapshot.speedKmh >= 4.32
    // 定位丢失不等于已回到路线。暂存已确认的偏离状态，恢复后按当前位置和朝向重新检查。
    let fixGap = navigating && live && !reliable
    // 在短连接路附近，GPS 可能先把进度卡住、再一次补回。比较整个进弯过程的
    // 净进度和这次定位的跳变，避免把补回的里程当作错过路口。
    let progress = rideView.lastRemaining - nav.remainingDistanceMeters
    let traveled = snapshot.speedKmh * dt / 3.6
    rideView.sinceProgress += traveled
    if !moving || rideView.turnFocus < 1.0 || rideView.lastRemaining < 0.0 {
        // 进弯前要确实贴近路线。地图匹配到身后的旧路段时，不能从该处开始计程。
        let backtrack = rideView.lastRemaining >= 0.0 && progress < -1.0
        rideView.entryHeading = backtrack || nav.offRouteMeters > 4.5 ? -1.0 : nav.riderHeadingDeg
        rideView.turnExcess = 0.0
    } else if rideView.entryHeading >= 0.0 {
        // 进弯后航向已改变约 35 度，就不能再用直行错过路口的条件判断。
        if dCos((nav.riderHeadingDeg - rideView.entryHeading) * DASH_PI / 180.0) < 0.82 {
            rideView.entryHeading = -1.0
            rideView.turnExcess = 0.0
            rideView.skipAt = -1.0
        } else {
            rideView.turnExcess += progress - traveled
        }
    }
    // 跳变后需沿新匹配路段继续前进，再按原有持续时间确认偏离。
    if !reliable || nav.offRouteMeters <= 4.5 || accuracy > 12.0 {
        rideView.skipAt = -1.0
        if !fixGap { rideView.skippedTurn = false }
    } else if moving && accuracy <= 5.0 && rideView.turnFocus > 0.0 && nav.offRouteMeters >= 9.0 && progress > rideView.sinceProgress + 7.0 {
        // 定位可靠且已经明显偏离时，保留原有的快速判断。
        rideView.skippedTurn = true
    } else if moving && !rideView.skippedTurn && rideView.turnExcess > 6.5 && progress > rideView.sinceProgress + 6.5 {
        rideView.skipAt = nav.remainingDistanceMeters
    } else if moving && rideView.skipAt >= nav.remainingDistanceMeters + 2.5 {
        rideView.skippedTurn = true
    }
    if !moving || dAbs(progress) > 0.1 { rideView.sinceProgress = 0.0 }
    // 重算期间保留偏离状态，避免短暂回到判断阈值内就重新显示原路口。
    if live && nav.status == NavigationStatus.rerouting {
        rideView.driftTime = 2.0
    } else if !fixGap && (!reliable || (!rideView.skippedTurn && nav.offRouteMeters <= 12.0)) {
        rideView.driftTime = 0.0
    } else if reliable && offRoute {
        rideView.driftTime = 2.0
    } else if rideView.driftTime < 2.0 {
        if moving && (rideView.skippedTurn || nav.offRouteMeters >= dMax(16.0, accuracy * 1.5)) {
            rideView.driftTime += dMin(dt, 1.0)
        } else {
            rideView.driftTime = 0.0
        }
    }
    if moving && rideMapMovingBack(nav: nav) {
        if rideView.lastRemaining >= 0.0 {
            rideView.backwardMeters = dMax(0.0, rideView.backwardMeters - progress)
        }
    } else if !fixGap {
        rideView.backwardMeters = 0.0
    }
    rideView.lastRemaining = reliable ? nav.remainingDistanceMeters : -1.0
    let opposite = rideView.backwardMeters >= dMax(10.0, accuracy)
    let checkRoute = rideView.driftTime >= 2.0 || opposite
    let guiding = navigating && !waitingForFix && !rideView.weakFix && !offRoute && !checkRoute
    // 投影到了路线末点不等于人已到站，尤其是终点旁的平行辅路。
    let unconfirmedEnd = nav.maneuver == NavigationManeuver.arrive && nav.remainingDistanceMeters < 0.5
    // 停车状态只控制路线上的出发提示，定位车标始终显示箭头。
    if snapshot.speedKmh <= 1.0 {
        rideView.stopped = true
    } else if snapshot.speedKmh >= 3.0 {
        rideView.stopped = false
    }
    let lookAhead = (navigating || nav.status == NavigationStatus.rerouting) && !nav.isNorthUp && !portrait
    let riderY = work.minY + work.height * (portrait ? 0.63 : (lookAhead ? 0.68 : 0.58))

    // 地图、路线和车标共用同一个锚点。全屏瓦片由 NinebotDash 高德导航提供。
    let baseColor = rgba(233.0, 239.0, 228.0)
    canvas.fillRect(rect: DashRect(x: 0.0, y: 0.0, width: w, height: h), color: baseColor)
    let mapHeading = nav.isNorthUp ? 0.0 : nav.mapHeadingDeg
    // 地图标签和转向卡一起过滤占位路名和引擎回填的终点名。
    let namedRoad = nav.nextRoadName != "" && nav.nextRoadName != "无名路" && nav.nextRoadName != "无名道路"
    let hasRoad = namedRoad && nav.maneuver != NavigationManeuver.arrive && nav.nextRoadName != nav.destinationName
    var approach = 0.0
    let turning = nav.maneuver != NavigationManeuver.straight && nav.maneuver != NavigationManeuver.arrive && nav.maneuver != NavigationManeuver.unknown
    if guiding && turning && nav.hasNextTurnPoint && nav.nextTurnDistanceMeters >= 0.0 {
        approach = smoothstep(dClamp((110.0 - nav.nextTurnDistanceMeters) / 85.0, 0.0, 1.0))
    }
    // 两次定位之间逐帧放大，25 米内保留立即特写。过弯后逐步回到巡航视野。
    if navigating && reactiveFX.dt > 0.0 {
        let limit = approach == 1.0 ? 1.0 : rideView.turnFocus + reactiveFX.dt * 1.5
        rideView.turnFocus = dClamp(approach, rideView.turnFocus - reactiveFX.dt / 0.75, limit)
    } else {
        rideView.turnFocus = approach
    }
    // 12～42 km/h 平滑拉远。按实际帧间隔滤波，等红灯和车速小幅变化时避免跳动。
    let fast = smoothstep(dClamp((snapshot.speedKmh - 12.0) / 30.0, 0.0, 1.0))
    let targetZoom = 2.0 - 0.52 * fast
    if reactiveFX.dt > 0.0 {
        rideView.cruiseZoom += (targetZoom - rideView.cruiseZoom) * (1.0 - dExp(-reactiveFX.dt / 0.7))
    } else {
        rideView.cruiseZoom = targetZoom
    }
    // 高速接近路口时优先看清出口，转弯后回到当前车速对应的视野。
    let nearZoom = dMax(1.8, rideView.cruiseZoom) * 1.28
    let zoom = rideView.cruiseZoom + (nearZoom - rideView.cruiseZoom) * rideView.turnFocus
    var mapScale = scale * zoom
    if nav.hasMapBackdrop {
        // 抵消引擎已应用到路线坐标的缩放，避免高速进弯时小屏幕叠加两次放大。
        let tileScale = dMax(0.35, nav.mapBackdropScale)
        let base = dMin(scale, 1.0) / tileScale
        let tileSize = dMax(256.0, nav.mapBackdropTilePx)
        // 保持车标锚点固定。近景和路口倍率已经能铺满时，不再重复放大。
        let fit = rideMapCoverScale(w: w, h: h, x: riderX, y: riderY, heading: mapHeading, nav: nav)
        // 旧瓦片边缘可能需要临时放大。换图后缓慢退回，避免高速斜向骑行时突然缩小。
        let previous = rideView.coverZoom
        rideView.coverZoom = fit / base
        if reactiveFX.dt > 0.0 {
            rideView.coverZoom = dMax(rideView.coverZoom, previous * (1.0 - dMin(0.025, 0.4 * reactiveFX.dt)))
        }
        // 首张瓦片到达前后引擎的米/像素不同。让底图与路线一起过渡，仍优先铺满屏幕。
        let actual = nav.mapScaleMetersPerPx * tileScale
        let old = rideView.tileMetersPerPixel
        rideView.tileMetersPerPixel = actual
        if old > 0.0 && actual > 0.0 && reactiveFX.dt > 0.0 {
            let step = dMin(0.025, 0.6 * reactiveFX.dt)
            rideView.tileMetersPerPixel = dClamp(actual, old * (1.0 - step), old * (1.0 + step))
        }
        let restore = actual > 0.0 ? actual / rideView.tileMetersPerPixel : 1.0
        mapScale = base * dMax(zoom * restore, rideView.coverZoom)
        let size = tileSize * tileScale * mapScale
        canvas.drawImage(
            name: "__nav_map_backdrop",
            cx: riderX, cy: riderY, width: size, height: size,
            anchorX: 0.5 + nav.mapBackdropOffsetX / tileSize,
            anchorY: 0.5 + nav.mapBackdropOffsetY / tileSize,
            rotationDeg: -mapHeading, alpha: 1.0
        )
    } else if !navigating && nav.status != NavigationStatus.rerouting {
        // 结束上一趟且已无底图时，丢弃边缘瓦片强制撑大的倍率。
        rideView.coverZoom = 0.0
        rideView.tileMetersPerPixel = 0.0
    } else if nav.mapScaleMetersPerPx > 0.0 {
        // 首次无图时记住蓝线比例，途中断图则沿用上一帧的比例。
        if rideView.tileMetersPerPixel <= 0.0 { rideView.tileMetersPerPixel = nav.mapScaleMetersPerPx }
        let base = dMin(scale, 1.0) * nav.mapScaleMetersPerPx / rideView.tileMetersPerPixel
        mapScale = base * dMax(zoom, rideView.coverZoom)
    }

    var nextBend = 0.0
    if navigating || nav.status == NavigationStatus.arrived {
        // 靠近路口和终点时给出口高亮、终点标记留出空间。
        let nearTurn = turning && nav.hasNextTurnPoint && dMax(dAbs(nav.nextTurnX), dAbs(nav.nextTurnY)) * mapScale < 65.0 * scale
        let nearEnd = nav.remainingDistanceMeters * mapScale <= 65.0 * scale * nav.mapScaleMetersPerPx
        let precise = nav.offRouteMeters <= 15.0 && (!live || snapshot.gpsAccuracyMeters <= 35.0)
        let departure = guiding && precise && rideView.stopped && snapshot.hasGPSFix && !nearTurn && !nearEnd
        drawRideMapRoute(canvas: canvas, points: nav.passedPoints, x: riderX, y: riderY, mapScale: mapScale, width: 4.0 * scale, color: rgba(129.0, 141.0, 151.0), showDirection: false, showDeparture: false)
        drawRideMapRoute(canvas: canvas, points: nav.upcomingPoints, x: riderX, y: riderY, mapScale: mapScale, width: 9.0 * scale, color: routeBlue, showDirection: guiding, showDeparture: departure)
        // 终点位于出口下方时向下挂牌，底部空间不够仍朝上。锐角折返时避开车标。
        let endBaseY = turning && nav.hasNextTurnPoint ? nav.nextTurnY : 0.0
        let endSign = (nav.destY - endBaseY) * mapScale > 4.0 * scale && riderY + nav.destY * mapScale + 25.0 * scale < work.maxY ? 1.0 : -1.0
        let endLabelY = riderY + nav.destY * mapScale + endSign * 15.0 * scale
        if nav.hasNextTurnPoint && guiding && turning {
            // 环岛转向点后的第一段可能还在环内，不能把它标成要驶出的路。
            if approach > 0.0 && precise && nav.maneuver != NavigationManeuver.roundabout {
                nextBend = drawRideMapExit(canvas: canvas, nav: nav, x: riderX, y: riderY, mapScale: mapScale, scale: scale)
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
                let half = (toDouble(strLen(road)) * roadSize + 16.0 * scale) * 0.5
                let labelY = ty - (24.0 + 5.0 * approach) * scale
                let topClearance = nextBend == 0.0 ? 137.0 : 175.0
                // 路口上方、右侧、左侧依次尝试。不遮住蓝线或出口，没有空间就只保留顶部指引。
                if labelY > work.minY + topClearance * scale && labelY < work.maxY - 103.0 * scale && ty < work.maxY {
                    let points = nav.upcomingPoints
                    let shifts = [0.0, half + 14.0 * scale, -half - 14.0 * scale]
                    for shift in shifts {
                        let labelX = tx + shift
                        if labelX - half <= work.minX || labelX + half >= work.maxX { continue }
                        if dAbs(labelX - riderX) < half + 21.0 * scale && dAbs(labelY - riderY) < 37.0 * scale { continue }
                        if nav.hasDestPoint && dAbs(labelX - riderX - nav.destX * mapScale) < half + 12.0 * scale && dAbs(labelY - endLabelY) < 29.0 * scale { continue }
                        // 标签矩形向外留出路线描边的宽度，再检查线段在水平、垂直及法线方向的投影。
                        let rx = half + 7.0 * scale
                        let ry = roadSize * 0.5 + 12.0 * scale
                        var clear = true
                        var ax = 0.0
                        var ay = 0.0
                        var first = true
                        for point in points {
                            let bx = riderX + point.x * mapScale - labelX
                            let by = riderY + point.y * mapScale - labelY
                            if !first && dMin(ax, bx) <= rx && dMax(ax, bx) >= -rx && dMin(ay, by) <= ry && dMax(ay, by) >= -ry {
                                if dAbs(ax * by - ay * bx) <= rx * dAbs(by - ay) + ry * dAbs(bx - ax) {
                                    clear = false
                                    break
                                }
                            }
                            ax = bx
                            ay = by
                            first = false
                        }
                        if clear {
                            canvas.save()
                            canvas.clipOutKeepouts()
                            canvas.drawText(text: road, x: labelX, y: labelY, size: roadSize, weight: DashFontWeight.bold, color: ink, align: DashTextAlign.center, strokeColor: surface, strokeWidthPercent: -16.0)
                            canvas.restore()
                            break
                        }
                    }
                }
            }
        }
        let clearOfRider = dMax(dAbs(nav.destX * mapScale), dAbs(endLabelY - riderY)) > 18.0 * scale
        if guiding && nav.hasDestPoint && clearOfRider {
            let ex = riderX + nav.destX * mapScale
            let ey = riderY + nav.destY * mapScale
            let red = rgba(185.0, 56.0, 56.0)
            canvas.drawLine(x1: ex, y1: ey, x2: ex, y2: ey + endSign * 10.0 * scale, color: red, width: 2.5 * scale)
            canvas.fillCircle(cx: ex, cy: endLabelY, radius: 10.0 * scale, color: surface)
            canvas.fillCircle(cx: ex, cy: endLabelY, radius: 8.0 * scale, color: red)
            canvas.drawText(text: "终", x: ex, y: endLabelY, size: 11.0 * scale, weight: DashFontWeight.bold, color: rgba(255.0, 255.0, 255.0), align: DashTextAlign.center)
        }
    }

    // 安卓定位在移动时提供行进方向。先让车标响应，底图与路线仍共用导航引擎的平滑朝向。
    var arrowDegrees = nav.isNorthUp ? nav.riderHeadingDeg : 0.0
    let movingFix = snapshot.hasGPSFix && snapshot.speedKmh >= 4.32 && snapshot.gpsAccuracyMeters >= 0.0 && snapshot.gpsAccuracyMeters <= 35.0
    if movingFix && live && snapshot.headingDegrees >= 0.0 && snapshot.headingDegrees < 360.0 {
        // 北向朝上时 mapHeading 为零。车头朝上时，随底图追上车头，夹角自然回到零。
        // 初次起步未拿到行进方向时，安卓默认值也为零。先沿用引擎方向，收到航向后允许正常转过正北。
        if snapshot.headingDegrees > 0.0 { rideView.seenHeading = true }
        if rideView.seenHeading || nav.riderHeadingDeg == 0.0 {
            arrowDegrees = snapshot.headingDegrees - mapHeading
        }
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
    let riderBlue = rgba(0.0, 79.0, 213.0)
    canvas.fillCircle(cx: riderX, cy: riderY, radius: 22.0 * scale, color: rgba(30.0, 109.0, 230.0, 0.17))
    canvas.strokePath(path: arrow, color: rgba(255.0, 255.0, 255.0), lineWidth: 5.5 * scale, cap: DashLineCap.round, join: DashLineJoin.round)
    canvas.fillPath(path: arrow, color: riderBlue)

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
        let mainHeight = (landmarks == "" ? 80.0 : 103.0) * scale
        let previewHeight = nextBend == 0.0 ? 0.0 : 38.0 * scale
        let guide = DashRect(x: guideX, y: work.minY + pad, width: guideW, height: mainHeight + previewHeight)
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
            // 引擎按 5 米取整，仍有距离时不应出现“0米”。
            if nav.nextTurnDistanceMeters > 0.0 && nav.nextTurnDistanceMeters < 5.0 {
                primary = "不足5米"
            }
            var action = navManeuverActionLabel(nav.maneuver)
            if nav.maneuver == NavigationManeuver.slightLeft { action = "向左前方" }
            if nav.maneuver == NavigationManeuver.slightRight { action = "向右前方" }
            secondary = action
            if nav.maneuver == NavigationManeuver.arrive {
                // 最后一段可能提前收到 arrive 动作，只有 arrived 状态才表示已经抵达。
                // 终点距离与行程卡用同一剩余里程，不再按转弯距离取整到 5 米。
                let remaining = nav.remainingDistanceMeters
                if remaining > 0.0 {
                    primary = remaining < 1000.0 ? fmt0(remaining) + "米" : navFormatRemainingDist(remaining)
                    if remaining < 5.0 { primary = "不足5米" }
                }
                primary = unconfirmedEnd ? "请核对终点位置" : "距终点 " + primary
                primarySize = dMin(primarySize, (guide.maxX - textX - pad) / toDouble(strLen(primary)))
                secondary = nav.destinationName
            } else if hasRoad {
                // 常规转弯固定为上行距离和动作、下行路名。长动作放不下时保留在路名前。
                let distanceAction = primary + " " + action
                let fitSize = (guide.maxX - textX - pad) / toDouble(strLen(distanceAction))
                if fitSize >= 20.0 * scale {
                    primary = distanceAction
                    primarySize = dMin(primarySize, fitSize)
                    secondary = nav.nextRoadName
                } else {
                    secondary = action + " · " + nav.nextRoadName
                }
            }
        } else if navigating {
            primary = "已偏离路线"
            if rideView.weakFix || (live && accuracy > 35.0) {
                primary = "定位精度不足"
            } else if waitingForFix {
                primary = "等待重新定位"
            } else if !offRoute {
                primary = opposite ? "请核对行驶方向" : "请核对路线"
            }
            secondary = "转向提示已暂停"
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
        if nextBend != 0.0 {
            // 预告弱于当前转向，距离从前一个路口算起。使用“弯”区别于导航下发的“转”。
            let dividerY = guide.minY + mainHeight
            let previewY = dividerY + previewHeight * 0.5
            let previewColor = rgba(187.0, 255.0, 222.0)
            let meters = roundInt(dAbs(nextBend) / 10.0) * 10
            let preview = "随后约 " + fmt0(toDouble(meters)) + " 米" + (nextBend > 0.0 ? "右弯" : "左弯")
            canvas.drawLine(x1: guide.minX + pad, y1: dividerY, x2: guide.maxX - pad, y2: dividerY, color: withAlpha(white, 0.25), width: scale)
            drawNavTurnGlyph(canvas: canvas, cx: guide.minX + 40.0 * scale, cy: previewY, scale: 1.0 * scale, maneuver: nextBend > 0.0 ? NavigationManeuver.right : NavigationManeuver.left, color: previewColor)
            let previewSize = dMin(18.0 * scale, (guide.maxX - textX - pad) / toDouble(strLen(preview)))
            canvas.drawText(text: preview, x: textX, y: previewY, size: previewSize, weight: DashFontWeight.bold, color: previewColor, align: DashTextAlign.left)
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
        total = unconfirmedEnd ? "路线末端" : "剩余 " + navFormatRemainingDist(dMax(0.0, nav.remainingDistanceMeters))
        let track = trip.width - 2.0 * pad
        let barY = trip.maxY - 10.0 * scale
        canvas.drawLine(x1: labelX, y1: barY, x2: labelX + track, y2: barY, color: edge, width: 4.0 * scale)
        if nav.routeProgress > 0.0 {
            canvas.drawLine(x1: labelX, y1: barY, x2: labelX + track * dMin(1.0, nav.routeProgress), y2: barY, color: guideGreen, width: 4.0 * scale)
        }
        if nav.remainingDurationSeconds > 0.0 {
            detail = navFormatRemainingTime(nav.remainingDurationSeconds)
        }
    }
    if !nav.hasMapBackdrop {
        detail = "等待街道底图"
    }
    if live {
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
