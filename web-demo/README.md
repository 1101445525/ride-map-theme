# 全屏骑行地图

双击 `index.html` 可预览杭州西湖周边地图。**开始演示** 会沿内置骑行线路移动定位箭头，并更新车速、转向提示和剩余路程。右上角可切换北向朝上、车头朝上和浏览器全屏。缩放或拖动地图后，点右侧定位按钮可回到当前位置。示例底图和线路已打包，可离线播放。

## 实时定位

在网页中点 **实时定位**，按浏览器提示授权。实时模式加载所在区域的在线底图，显示定位精度，并读取设备提供的速度和航向。路线与转向提示来自示例线路，实时模式用于巡航。

浏览器如果限制了从文件打开时的定位，在示例目录运行 `node serve.mjs`，再打开终端显示的本机地址。部署到 HTTPS 也可以使用定位。在线底图由 OpenFreeMap 提供。

## 源码参考

- `drawPureMapTheme` 先绘制铺满屏幕的地图、路线和定位箭头，再绘制车速、转向信息和罗盘。 [NinebotDash 主题入口](https://github.com/zyfzsi/NinebotDash/blob/v1.7.0/Sources/NinebotDashCore/Themes/PureMapTheme.swift#L1367)
- `drawPureMapFullScreenBackdrop` 按导航状态选择真实底图或示意底图。北向模式固定地图方向并旋转箭头，车头朝上时地图随航向旋转。 [NinebotDash 地图渲染](https://github.com/zyfzsi/NinebotDash/blob/v1.7.0/Sources/NinebotDashCore/Themes/PureMapTheme.swift#L681)
- `DashboardController` 在巡航时也会给全屏主题加载底图，并让主题自行处理简易导航设置。 [NinebotDash 定位与底图更新](https://github.com/zyfzsi/NinebotDash/blob/v1.7.0/iOSApp/DashboardController.swift#L954)

网页的结构和响应式仪表布局分别在 `index.html` 和 `styles.css`。路线播放、浏览器定位和地图朝向在 `ride-map.js`，离线地图和示例线路在 `demo-data.js`。

## 数据来源

示例地区的地图数据来自 OpenStreetMap 贡献者，经 OpenFreeMap 和 OpenMapTiles 提供，按 ODbL 授权。示例线路由 FOSSGIS 的 OSRM 自行车服务计算。MapLibre GL JS 5.24.1 的许可证随附在 `vendor/LICENSE.txt`。 [OpenStreetMap 版权与授权](https://www.openstreetmap.org/copyright) · [OpenFreeMap](https://openfreemap.org/) · [FOSSGIS 路由服务](https://routing.openstreetmap.de/)
