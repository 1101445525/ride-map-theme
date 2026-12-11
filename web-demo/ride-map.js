(() => {
  'use strict';

  const read = id => document.getElementById(id);
  const surface = read('ride-map');
  const dashboard = surface.querySelector('.dashboard');
  const demo = window.rideDemo;
  const maplibre = window.maplibregl;
  const onlineStyle = 'https://tiles.openfreemap.org/styles/liberty';
  const initialDistance = 290;
  const reducedMotion = matchMedia('(prefers-reduced-motion: reduce)');
  const icons = {
    play: '<path d="M8 5.5v13l10-6.5z" fill="currentColor" stroke="none"/>',
    pause: '<path d="M9 6.5v11m6-11v11" stroke-width="2.3"/>'
  };
  const turnArrows = { straight: '↑', left: '↰', right: '↱', 'slight left': '↖', 'slight right': '↗', uturn: '↶' };

  function notice(message = '', kind = '') {
    const element = read('notice');
    element.hidden = message === '';
    element.dataset.kind = kind;
    if (element.textContent !== message) element.textContent = message;
  }

  function mapUnavailable() {
    surface.querySelectorAll('button').forEach(button => { button.disabled = true; });
    notice('地图无法启动，请使用已开启图形加速的 Chrome 或 Edge。');
  }

  if (!demo || !maplibre) {
    mapUnavailable();
    return;
  }

  const radians = Math.PI / 180;
  const normalize = degrees => (degrees + 360) % 360;

  function measureLeg(start, end) {
    const east = (end[0] - start[0]) * Math.cos((start[1] + end[1]) * radians / 2);
    const north = end[1] - start[1];
    return {
      length: Math.hypot(east, north) * radians * 6371008.8,
      heading: normalize(Math.atan2(east, north) / radians)
    };
  }

  let totalDistance = 0;
  const legs = demo.route.slice(1).map((end, index) => {
    const start = demo.route[index];
    const { length, heading } = measureLeg(start, end);
    totalDistance += length;
    return { start, end, length, heading, finish: totalDistance };
  }).filter(leg => leg.length > 0);
  const turns = demo.turns.map(turn => ({ ...turn, at: turn.at * totalDistance / demo.routeDistance }));

  function sampleDemo(distance) {
    const leg = legs.find(item => item.finish >= distance) || legs.at(-1);
    const fraction = Math.max(0, Math.min(1, 1 - (leg.finish - distance) / leg.length));
    return {
      position: [
        leg.start[0] + (leg.end[0] - leg.start[0]) * fraction,
        leg.start[1] + (leg.end[1] - leg.start[1]) * fraction
      ],
      heading: leg.heading,
      speed: distance >= totalDistance ? 0 : 24 + Math.sin(distance / 130) * 2
    };
  }

  function demoStyle() {
    const filter = kind => ['==', ['get', 'kind'], kind];
    const area = (kind, color) => ({
      id: kind, type: 'fill', source: 'west-lake', filter: filter(kind), paint: { 'fill-color': color }
    });
    const line = (id, kind, paint) => ({
      id, type: 'line', source: 'west-lake', filter: filter(kind),
      layout: { 'line-cap': 'round', 'line-join': 'round' }, paint
    });
    const width = (small, large) => ['interpolate', ['linear'], ['zoom'], 14, small, 17, large];
    return {
      version: 8,
      sources: {
        'west-lake': { type: 'geojson', data: demo.geography, maxzoom: 16, tolerance: .65 },
        route: { type: 'geojson', data: { type: 'LineString', coordinates: demo.route } }
      },
      layers: [
        { id: 'land', type: 'background', paint: { 'background-color': '#eef0e8' } },
        area('block', '#e5e8e1'),
        area('green', '#dce9d6'),
        area('water', '#bddbe4'),
        line('stream', 'waterway', { 'line-color': '#bddbe4', 'line-width': width(1, 3.5) }),
        line('rail', 'rail', { 'line-color': '#bdc5bc', 'line-width': 1.5, 'line-dasharray': [3, 3] }),
        line('path', 'path', { 'line-color': '#fcfcf6', 'line-width': width(.8, 2.9) }),
        line('minor-edge', 'minor', { 'line-color': '#d7ded3', 'line-width': width(1.25, 6.4) }),
        line('minor', 'minor', { 'line-color': '#fdfdf7', 'line-width': width(.8, 5.2) }),
        line('major-edge', 'major', { 'line-color': '#d7dccc', 'line-width': width(2.1, 10.5) }),
        line('major', 'major', { 'line-color': '#fffcf2', 'line-width': width(1.4, 8.6) }),
        {
          id: 'route-edge', type: 'line', source: 'route',
          layout: { 'line-cap': 'round', 'line-join': 'round' },
          paint: { 'line-color': '#fdfff9', 'line-width': width(8, 13) }
        },
        {
          id: 'route', type: 'line', source: 'route',
          layout: { 'line-cap': 'round', 'line-join': 'round' },
          paint: { 'line-color': '#137965', 'line-width': width(4.5, 8.5) }
        }
      ]
    };
  }

  let progress = initialDistance;
  let reading = sampleDemo(progress);
  let mode = 'demo';
  let headingUp = false;
  let following = true;
  let frame = 0;
  let lastFrame = 0;
  let watchId = null;
  let watchGeneration = 0;
  let lastFix = null;
  let map;

  function demoZoom() {
    const width = surface.clientWidth;
    const narrow = width <= 680;
    const height = surface.clientHeight - (narrow ? dashboard.offsetHeight : 0);
    const limit = narrow ? 14.22 + Math.log2(width / 390) : 14.95;
    return Math.min(limit, Math.max(13.8, 14.8 + Math.log2(height / 900)));
  }

  try {
    map = new maplibre.Map({
      container: 'map',
      style: demoStyle(),
      center: reading.position,
      zoom: demoZoom(),
      minZoom: 2,
      maxZoom: 20,
      maxBounds: demo.bounds,
      attributionControl: false,
      dragRotate: false,
      touchPitch: false,
      maxPitch: 0
    });
  } catch {
    mapUnavailable();
    return;
  }

  map.touchZoomRotate.disableRotation();
  const riderElement = document.createElement('div');
  riderElement.className = 'rider';
  riderElement.innerHTML = '<span class="rider-arrow"></span>';
  riderElement.setAttribute('aria-hidden', 'true');
  const rider = new maplibre.Marker({ element: riderElement, rotationAlignment: 'map' })
    .setLngLat(reading.position).addTo(map);

  const destinationElement = document.createElement('div');
  destinationElement.className = 'destination';
  destinationElement.setAttribute('aria-hidden', 'true');
  const destination = new maplibre.Marker({ element: destinationElement })
    .setLngLat(demo.route.at(-1));
  const demoMarkers = demo.places.map(place => {
    const element = document.createElement('span');
    element.className = 'map-place' + (place.water ? ' water' : place.park ? ' park' : '');
    element.textContent = place.name;
    element.setAttribute('aria-hidden', 'true');
    return new maplibre.Marker({ element }).setLngLat(place.coordinates);
  });

  function toggleDemoMarkers(visible) {
    for (const marker of [...demoMarkers, destination]) {
      if (visible) marker.addTo(map);
      else marker.remove();
    }
    if (visible) updatePlaceLabels();
  }

  function updatePlaceLabels() {
    if (mode === 'live') return;
    const { clientWidth: width, clientHeight: height } = surface;
    for (const marker of demoMarkers) {
      const element = marker.getElement();
      const { x, y } = map.project(marker.getLngLat());
      const side = element.offsetWidth / 2 + 4;
      const end = element.offsetHeight / 2 + 4;
      // 地名只在完整进入视口时显示，避免裁出半个地名。
      element.style.visibility = x >= side && x <= width - side && y >= end && y <= height - end ? '' : 'hidden';
    }
  }

  function viewPadding() {
    const { clientWidth: width, clientHeight: height } = surface;
    // 让箭头避开仪表层，并为行驶方向留出更多可见地图。
    return width <= 680
      ? { left: 0, right: Math.min(width / 3, 132), top: 0, bottom: Math.min(dashboard.offsetHeight * .62, height * .3) }
      : { left: Math.min(width * .25, dashboard.offsetWidth), right: 0, top: height * .18, bottom: 0 };
  }

  function moveCamera(duration = 0, zoom = map.getZoom()) {
    const camera = {
      center: following ? reading.position : map.getCenter(),
      bearing: headingUp ? reading.heading : 0,
      zoom,
      padding: viewPadding()
    };
    if (duration && !reducedMotion.matches) map.easeTo({ ...camera, duration });
    else map.jumpTo(camera);
  }

  function updateRider() {
    rider.setLngLat(reading.position).setRotation(reading.heading);
    read('speed').textContent = reading.speed == null ? '—' : Math.round(reading.speed);
    if (following) moveCamera();
  }

  function updateControls() {
    const live = mode === 'live';
    read('ride-mode').textContent = live ? '实时定位' : mode === 'locating' ? '等待定位' : '路线演示';
    read('ride-mode').toggleAttribute('data-live', live);
    read('location-label').textContent = live ? '停止定位' : mode === 'locating' ? '取消定位' : '实时定位';
    read('play-label').textContent = frame ? '暂停演示' : live ? '路线演示' : progress >= totalDistance ? '重播路线' : '开始演示';
    read('play-icon').innerHTML = frame ? icons.pause : icons.play;
    read('play-demo').disabled = mode === 'locating';
    read('trip-metrics').hidden = live;
  }

  function setMetric(id, value) {
    // 单位是静态标签。只改数字，避免播放过程中替换节点。
    read(id).firstChild.nodeValue = value + ' ';
  }

  function showDemoReading() {
    const remaining = Math.max(0, totalDistance - progress);
    const turn = turns.find(item => item.at > progress + 5) || turns.at(-1);
    const nextDistance = Math.max(0, turn.at - progress);
    read('next-distance').textContent = remaining <= 1 ? '路线演示完成' : '约 ' + Math.round(nextDistance / 5) * 5 + ' 米后';
    read('turn-title').textContent = remaining <= 1 ? '已到达终点' : turn.title;
    read('turn-road').textContent = turn.road;
    read('turn-icon').textContent = remaining <= 1 ? '✓' : turnArrows[turn.direction] || '↑';
    setMetric('remaining-distance', (remaining / 1000).toFixed(1));
    setMetric('remaining-time', Math.ceil(remaining / (24 / 3.6) / 60));
    updateRider();
  }

  function playFrame(now) {
    const delta = Math.min(.15, (now - lastFrame) / 1000);
    lastFrame = now;
    // 4 倍播放固定路线，速度表仍显示该路线的模拟骑行速度。
    progress = Math.min(totalDistance, progress + reading.speed / 3.6 * 4 * delta);
    const sample = sampleDemo(progress);
    const turnDelta = (sample.heading - reading.heading + 540) % 360 - 180;
    sample.heading = normalize(reading.heading + turnDelta * Math.min(1, delta * 8));
    reading = sample;
    showDemoReading();
    if (progress < totalDistance) frame = requestAnimationFrame(playFrame);
    else pauseDemo();
  }

  function pauseDemo() {
    cancelAnimationFrame(frame);
    frame = 0;
    updateControls();
  }

  function setFollowing(value) {
    following = value;
    read('recenter').setAttribute('aria-pressed', String(value));
  }

  function stopWatch() {
    watchGeneration++;
    if (watchId !== null) navigator.geolocation.clearWatch(watchId);
    watchId = null;
    lastFix = null;
  }

  function showDemo() {
    const fromLive = mode === 'live';
    stopWatch();
    mode = 'demo';
    if (fromLive) {
      map.setMaxBounds(demo.bounds);
      map.setStyle(demoStyle(), { diff: false });
      toggleDemoMarkers(true);
      setFollowing(true);
    }
    reading = sampleDemo(progress);
    updateControls();
    showDemoReading();
    if (fromLive) moveCamera(0, demoZoom());
  }

  function useLocation(fix, generation) {
    if (generation !== watchGeneration) return;
    const { latitude, longitude, heading, speed, accuracy } = fix.coords;
    if (![latitude, longitude].every(Number.isFinite)) return;
    if (lastFix && fix.timestamp < lastFix.timestamp) return;
    const position = [longitude, latitude];
    let nextHeading = Number.isFinite(heading) ? normalize(heading) : (lastFix ? reading.heading : 0);
    if (!Number.isFinite(heading) && lastFix) {
      const movement = measureLeg(lastFix.position, position);
      if (movement.length > Math.max(8, accuracy, lastFix.accuracy)) nextHeading = movement.heading;
    }
    lastFix = { position, accuracy, timestamp: fix.timestamp };
    reading = { position, heading: nextHeading, speed: Number.isFinite(speed) && speed >= 0 ? speed * 3.6 : null };

    if (mode === 'locating') {
      mode = 'live';
      toggleDemoMarkers(false);
      map.setMaxBounds(null);
      map.setStyle(onlineStyle, { diff: false });
      setFollowing(true);
      moveCamera(0, 16);
      updateControls();
    }
    if (read('notice').dataset.kind === 'gps') notice();
    read('next-distance').textContent = '定位精度';
    read('turn-title').textContent = Number.isFinite(accuracy) ? '± ' + Math.round(accuracy) + ' 米' : '位置已更新';
    read('turn-road').textContent = '骑行巡航';
    read('turn-icon').textContent = '◎';
    updateRider();
  }

  function locationError(error, generation) {
    if (generation !== watchGeneration) return;
    if (mode === 'live' && error.code !== 1) {
      reading.speed = null;
      updateRider();
      notice('定位信号暂时不可用，地图保留上次位置。', 'gps');
      return;
    }
    showDemo();
    notice(error.code === 1 ? '请在浏览器中允许定位后重试。' : '暂未获取位置，可以重试或播放路线。', 'gps');
  }

  read('live-location').addEventListener('click', () => {
    if (mode !== 'demo') {
      showDemo();
      notice();
      return;
    }
    if (!window.isSecureContext || !navigator.geolocation) {
      notice('实时定位需要浏览器支持，请使用本地预览地址或 HTTPS 打开。', 'gps');
      return;
    }

    pauseDemo();
    mode = 'locating';
    updateControls();
    notice('正在请求位置，请按浏览器提示授权。', 'gps');
    const generation = ++watchGeneration;
    watchId = navigator.geolocation.watchPosition(
      fix => useLocation(fix, generation),
      error => locationError(error, generation),
      { enableHighAccuracy: true, maximumAge: 3000, timeout: 12000 }
    );
  });

  read('play-demo').addEventListener('click', () => {
    if (frame) {
      pauseDemo();
      return;
    }
    if (mode === 'live') showDemo();
    if (progress >= totalDistance) progress = initialDistance;
    reading = sampleDemo(progress);
    setFollowing(true);
    notice();
    lastFrame = performance.now();
    frame = requestAnimationFrame(playFrame);
    updateControls();
  });

  read('orientation').addEventListener('click', () => {
    headingUp = !headingUp;
    read('orientation').setAttribute('aria-pressed', String(headingUp));
    read('orientation-label').textContent = headingUp ? '车头朝上' : '北向上';
    moveCamera(300);
  });
  map.on('rotate', () => {
    read('compass-needle').style.transform = 'rotate(' + -map.getBearing() + 'deg)';
  });
  map.on('move', updatePlaceLabels);
  map.on('dragstart', () => setFollowing(false));
  map.on('zoomstart', event => {
    if (event.originalEvent) setFollowing(false);
  });
  read('recenter').addEventListener('click', () => {
    setFollowing(true);
    moveCamera(380);
  });
  read('zoom-in').addEventListener('click', () => map.setZoom(map.getZoom() + 1));
  read('zoom-out').addEventListener('click', () => map.setZoom(map.getZoom() - 1));

  // 容器已经铺满视口。支持 Fullscreen API 的浏览器可以再收起浏览器界面。
  const fullscreen = read('fullscreen');
  fullscreen.hidden = !document.fullscreenEnabled;
  fullscreen.addEventListener('click', async () => {
    try {
      if (document.fullscreenElement === surface) await document.exitFullscreen();
      else await surface.requestFullscreen();
    } catch {
      notice('浏览器未能切换全屏，可以重试。');
    }
  });
  document.addEventListener('fullscreenchange', () => {
    const active = document.fullscreenElement === surface;
    fullscreen.setAttribute('aria-pressed', String(active));
    fullscreen.setAttribute('aria-label', active ? '退出全屏' : '打开全屏');
    fullscreen.title = active ? '退出全屏' : '打开全屏';
    map.resize();
    moveCamera();
  });

  map.on('error', () => {
    if (mode === 'live' && read('notice').dataset.kind !== 'gps') {
      notice('在线底图加载遇到问题，定位数据仍可更新。', 'tiles');
    }
  });
  map.on('idle', () => {
    if (read('notice').dataset.kind === 'tiles' && map.areTilesLoaded()) notice();
  });
  new ResizeObserver(() => {
    surface.style.setProperty('--dashboard-height', dashboard.offsetHeight + 'px');
  }).observe(dashboard);
  map.on('resize', () => moveCamera());
  window.addEventListener('pagehide', () => {
    if (mode !== 'demo') showDemo();
    pauseDemo();
  });

  toggleDemoMarkers(true);
  updateControls();
  showDemoReading();
})();
