# Flutter Native Maps · 架构决策

当前是一份可独立构建的多平台插件源码，不依赖任何宿主应用。**同一套 Dart 契约，共用同一发布周期；原生差异停在适配器。** 在第三方提供实现或平台需要独立发版之前不拆包，也不建立没有第二个实现的全局平台单例。

```text
Host (business state, permissions, provider credentials)
  └─ NativeMap (immutable Scene) ── MapController (commands)
       └─ MapSession per view ID ── MapEvents per view ID
            └─ Pigeon MapHost ⇄ Flutter API
                 ├─ PlatformMap → AppleMap → AppleOverlays
                 └─ GoogleMapView → GoogleOverlays
```

## 状态所有权

- 宿主拥有数据与业务规则。定位、搜索、算路、轨迹存储、路线来源合规、面板和样式预设均在宿主。插件不请求定位、不解析业务 ID、不内置密钥、不保存轨迹。
- `lib/flutter_native_maps.dart` 是唯一导出面。公开值对象负责校验；`Scene` 拍摄不可变快照、校验 ID 唯一性、构建差量。原生只保留渲染句柄，不反向成为业务数据源。
- `NativeMap` 创建视图、绑定回调。`initialCamera` 仅用于创建；视角随后归原生地图管理。`MapController` 只有命令，不重复提供声明式状态的写入口。
- `MapSession` 将重建合并成一个待处理快照。只允许一个补丁在途，只有成功应答才推进基线。失败时报告错误，丢弃基线；相同失败场景不自动重试，下次场景变化重置插件自己的要素并全量同步，不无限重试、不清空其他图层。
- 每个 Flutter 引擎的 `viewId` 经 `messageChannelSuffix` 隔离。Android 主动释放监听、协程和原生视图；iOS 把通道持有的适配器与负责注销的视图所有者分开，避免循环持有。销毁后的控制器调用失败，迟到的初始化结果不会触发 `onReady`。

## 原生与协议边界

`pigeon/messages.dart` 是唯一消息定义，固定生成器版本，三端产物一起提交。`MapHost` 本身就是注入给会话、可用测试替身替换的内部接口。不要再套一层无行为的转发类。公共类型与传输类型不互相导出；枚举用穷举映射，禁止持久化序号。若未来拆分 federated plugin，各端生成代码与对应适配器必须同包同版。

- Android 使用混合合成，避免地图初始化后才加入的 SurfaceView 被当作普通纹理。测量低端设备的手势与浮层帧耗时后再考虑其他渲染模式。
- iOS 使用 MKMapView。按当前视图宽高和世界投影换算 zoom，不把 zoom 直接当米数。iOS 16+ 用 `preferredConfiguration`，15 使用兼容路径。相机命令应答不是动画结束通知；需要最终坐标时使用 `onCameraIdle`。
- 平台异常通过 `_invoke` 转成 `MapException`；命令由调用者捕获，初始化/场景同步/地图加载失败通过 `onError`。错误信息不是业务分支依据，禁止记录坐标、轨迹、密钥等敏感内容。

## 扩展顺序

1. 先定义用户可观察的效果、单位、失败行为和平台对照测试，再改公共契约和协议。新增图标来源优先使用携带参数的密封类型；可选能力确有平台差异时引入能力查询，不先暴露空壳能力或任意扩展字典。
2. 下一批候选：图标与锚点、四边独立内边距、投影转换、朝向和倾角。公交、原生文字标签控制、逐向导航尚未实现；不以交通拥堵、隐藏 POI 或画线替代这些能力。
3. 大轨迹现按整条变化的线下发；只在有性能数据后加入分段追加。标记、折线的差量减少跨端传输，并不消除 Dart 侧的遍历成本。
4. 若需要独立导航 SDK，先做依赖互斥与授权评审。不要在同一 Android 宿主强行叠加 Google Maps SDK 和 Navigation SDK。
