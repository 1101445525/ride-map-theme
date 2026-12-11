# 全屏骑行地图

适用于 NinebotDash 的独立浅色主题，改编于 2026-12-11。高德街道地图铺满屏幕，绿色路线和定位箭头随导航更新，左侧显示车速、转向和剩余里程。地图朝向沿用 App 的「路线与显示偏好」。

## 导入

1. 使用支持热加载主题的 NinebotDash v1.7.0 或更新版本。
2. 在 **主题 → 主题市场 / 导入 → Git / ZIP** 打开导入页，粘贴本 GitHub 仓库的 HTTPS 地址。
3. 导入后选择 **全屏骑行地图** 并应用。要加载街道底图，在 **高德骑行导航** 保存并验证高德 Web 服务 Key，并授权定位。
4. 回到 **仪表**，点 **全屏仪表** 在手机上使用，或连接车机后点 **开始投屏**。

离线包可在同一页用 **导入本地 ZIP / .ndtheme** 安装。主题在 App 内使用 NinebotDash 自带的定位与路线规划。

## 源码

- `RideMapTheme.swift` 绘制全屏街道底图、路线、定位箭头和仪表层。
- `theme.json` 声明入口和全屏导航能力。
- `web-demo/` 是独立网页演示，打开其中的 `index.html` 可播放杭州西湖示例路线。

主题基于 NinebotDash 的 DashCanvas 和高德导航数据接口，地图锚点的实现参考了原项目的全屏地图主题。 [原主题源码](https://github.com/zyfzsi/NinebotDash/blob/v1.7.0/Sources/NinebotDashCore/Themes/PureMapTheme.swift) · [Git 主题导入规范](https://github.com/zyfzsi/NinebotDash/blob/v1.7.0/docs/HOT_THEME_REPO_SPEC.md)

Swift 主题按 GPL-3.0-only 与随附的 NOTICE 发布。网页示例使用的地图数据与 MapLibre 组件保留各自的授权说明。 [网页数据来源](web-demo/README.md)
