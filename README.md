# 全屏骑行地图

适用于 NinebotDash 的独立浅色主题。导航时，上方显示转向箭头、距路口的距离和下一条路名，下方显示车速、剩余距离和预计用时。绿色路线上的白色箭头指向前方，已走路段显示为灰色。蓝色箭头标出当前位置，地图上另有下一路口和终点标记。

底图按屏幕、航向和当前瓦片的可用范围缩放。街道名称和兴趣点来自 NinebotDash 提供的高德底图，地图朝向沿用 App 的「路线与显示偏好」。巡航时收起转向卡，留出位置看街道。

导航引擎提供下一转向点时，距该点 140 米内逐渐放大，35 米内最多额外放大 10%。转向后按下一段路线的距离调整视野。地图、路线和标记同步缩放，仪表文字保持原大小。

导航指引或下一条路名中出现「红绿灯」「信号灯」或「地铁」时，转向卡会列出相应地标。独立的设施点位和实时灯色需要 App 提供坐标或信号数据；当前主题只能显示原底图标注与指引信息。

## 安卓手机切换远近

1. 将原主题更新到 1.2.2，它在列表中显示为「全屏骑行地图 · 远景」。首次使用可通过仓库根地址导入。[远景导入地址](https://github.com/1101445525/ride-map-theme)
2. 在「主题 → 主题市场 / 导入 → Git / ZIP」额外导入一次近景。[近景导入地址](https://github.com/1101445525/ride-map-theme/tree/main/near)
3. 进入手机全屏仪表，轻点屏幕，在底部主题栏点「远景」或「近景」。近景是同位置远景的 1.2 倍。若顶部画质按钮显示「1x 省电」，点一下切到「原生高清」，可提升整幅仪表的渲染清晰度。街道路名的细节仍取决于 App 下载的高德底图。

## 提示「暂未获取到当前位置」

安卓 NinebotDash v1.7.0 从系统 GPS 取得起点后才会规划路线。开启手机的「位置信息」，在「设置 → 应用 → NinebotDash → 权限 → 位置信息」选择「仅在使用时允许」，并开启「使用精确位置」。到室外开阔处打开手机全屏仪表，看到「GPS 已定位」后再规划路线。如果显示「GPS 信号弱」，App 仍在等待符合精度要求的坐标；「GPS 已定位 · 等待底图」说明手机已取得定位，地图仍在加载。[安卓定位源码](https://github.com/zyfzsi/NinebotDash/blob/v1.7.0/AndroidApp/app/src/main/java/com/zyfzsi/ninebotdash/sensor/AndroidLocationMotionProvider.kt#L496)

## 导入

1. 使用支持热加载主题的 NinebotDash v1.7.0 或更新版本。
2. 在 **主题 → 主题市场 / 导入 → Git / ZIP** 打开导入页，粘贴本 GitHub 仓库的 HTTPS 地址。
3. 导入后选择 **全屏骑行地图** 并应用。要加载街道底图，在 **高德骑行导航** 保存并验证高德 Web 服务 Key，并授权定位。
4. 回到 **仪表**，点 **全屏仪表** 在手机上使用，或连接车机后点 **开始投屏**。

离线包可在同一页用 **导入本地 ZIP / .ndtheme** 安装。主题在 App 内使用 NinebotDash 自带的定位与路线规划。

## 更新

通过本仓库地址安装后，NinebotDash v1.7.0 会在启动时联网检查 `main` 分支。发现新版，首页会显示「发现 N 个主题有更新」，点「一键更新」即可下载并安装。在主题库里也能通过「可更新(N)」查看更新。

如果之前用本地 ZIP 或 `.ndtheme` 安装，请在 **Git / ZIP** 页用本仓库地址导入一次，并选用 Git 来源的主题，之后就能收到更新提示。

## 源码

- `RideMapTheme.swift` 绘制全屏街道底图、路线、定位箭头和仪表层。
- `theme.json` 声明入口和全屏导航能力。
- 修改远景源码或补丁版本号后，运行 `python tools/sync_near.py` 同步 `near/` 的可导入文件。
- `web-demo/` 是独立网页演示，打开其中的 `index.html` 可播放杭州西湖示例路线。

主题基于 NinebotDash 的 DashCanvas 和高德导航数据接口，地图锚点的实现参考了原项目的全屏地图主题。 [原主题源码](https://github.com/zyfzsi/NinebotDash/blob/v1.7.0/Sources/NinebotDashCore/Themes/PureMapTheme.swift) · [Git 主题导入规范](https://github.com/zyfzsi/NinebotDash/blob/v1.7.0/docs/HOT_THEME_REPO_SPEC.md)

Swift 主题按 GPL-3.0-only 与随附的 NOTICE 发布。网页示例使用的地图数据与 MapLibre 组件保留各自的授权说明。 [网页数据来源](web-demo/README.md)
