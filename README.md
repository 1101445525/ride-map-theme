# 全屏骑行地图

适用于 NinebotDash 的独立浅色主题。导航时，上方显示转向箭头、距路口的距离和下一条路名，下方显示车速、剩余距离和预计用时。绿色路线上的白色箭头指向前方，已走路段显示为灰色。蓝色箭头标出当前位置，地图上另有下一路口和终点标记。

底图按屏幕、航向和当前瓦片的可用范围缩放。街道名称和兴趣点来自 NinebotDash 提供的高德底图，地图朝向沿用 App 的「路线与显示偏好」。巡航时收起转向卡，留出位置看街道。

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
- `web-demo/` 是独立网页演示，打开其中的 `index.html` 可播放杭州西湖示例路线。

主题基于 NinebotDash 的 DashCanvas 和高德导航数据接口，地图锚点的实现参考了原项目的全屏地图主题。 [原主题源码](https://github.com/zyfzsi/NinebotDash/blob/v1.7.0/Sources/NinebotDashCore/Themes/PureMapTheme.swift) · [Git 主题导入规范](https://github.com/zyfzsi/NinebotDash/blob/v1.7.0/docs/HOT_THEME_REPO_SPEC.md)

Swift 主题按 GPL-3.0-only 与随附的 NOTICE 发布。网页示例使用的地图数据与 MapLibre 组件保留各自的授权说明。 [网页数据来源](web-demo/README.md)
