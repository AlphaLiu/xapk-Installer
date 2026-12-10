# XAPK 安装器

在 Android 手机上直接把 `.xapk` / `.apks` / 单个 `.apk` 装成本机应用：解析分包，用系统 `PackageInstaller` 一次性
提交全部原始 split APK（**不重新签名**），装完把 `.obb` 写到 `Android/obb/<包名>/`。

因为签名不变，所以可以覆盖官方版本安装、后续也能用官方渠道更新——这是“合并成单个 apk”
做不到的（合并必须重签临时密钥，会触发 `INSTALL_FAILED_UPDATE_INCOMPATIBLE`）。

功能：选取 `.xapk` / `.apks` / 单个 `.apk` → 分组展示基础包 / 架构 ABI / 屏幕密度 / 语言资源 / 功能模块（含图标、
体积、已装版本对比；单包 APK 直接显示一个基础包）→ 一键安装并显示进度 → 可选写入 OBB → 直接打开应用；失败时显示系统
原始状态码，日志面板可复制。

## 在 MIUI 上使用（小米 / 红米，重要）

MIUI 默认会拦截「应用从后台拉起系统安装确认页」，表现为：点安装后**没有任何弹窗**，最后只看到
「安装弹窗被系统拦截」或「用户拒绝了本次安装」（系统回的都是 `STATUS_FAILURE_ABORTED`）。装之前先做这几步：

1. **关闭「MIUI 优化」**（关键）：
   设置 → 更多设置 → 开发者选项 → 拉到页面最底部 → 关闭「启用 MIUI 优化」。
   部分机型需要**重启手机**后生效。
2. 同时给本应用两个权限（是两套不同的权限，只给一个不够）：
   设置 → 应用管理 → XAPK 安装器 → 其他权限 → 「后台弹出界面」+「悬浮窗」。
3. 开发者选项里打开「USB 安装」（部分机型必须，否则程序化安装直接失败）。
4. 部分安全中心/纯净模式会二次拦截，把本应用加入白名单或临时关闭。

> 关闭 MIUI 优化会影响其他应用的图标、通知和后台行为，装完后可以再打开（同样需要重启）。
> 结果是 `INSTALL_FAILED_BLOCKED` / `INSTALL_FAILED_ABORTED` 之外的错误码时，以失败页显示的原始状态码为准。

其他厂商（ColorOS / EMUI / HyperOS）同理：优先找「后台弹出界面」类权限，华为/荣耀还要关掉「纯净模式」。

## 开发环境

| 依赖 | 版本 |
| --- | --- |
| Flutter | 3.50+（Dart 3.14+） |
| JDK | 17+，**最高 25** |
| Android SDK | Platform 36 / Build-Tools 36 |
| 设备 | Android 8.0+（minSdk 26），需开启 USB 调试 |

JDK 有**上界**：Gradle 9.5 内置的 Groovy 3 读不了 Java 26+ 的 class 文件，而依赖链里
`shared_preferences_android` 引入的插件 `jni` 的 Android 端仍是 Groovy 脚本，用 JDK 26/27
构建会在语义分析阶段报 `Unsupported class file major version`。`tool/build.dart` 会自动为
Gradle 挑一个兼容的 JDK，无需手动改 `JAVA_HOME`；直接跑 `flutter build apk` 时请自行用
`flutter config --jdk-dir=<JDK 25 路径>` 指过去。

```bash
flutter pub get
flutter devices                 # 确认已连上模拟器/真机
flutter run                     # 热重载调试
adb logcat -s XapkInstaller:D   # 原生侧日志
```

代码结构（Feature-First + 分层 + MVVM）：

```
lib/
  main.dart                      入口：读取主题偏好、装配依赖
  app.dart                       应用根：主题、路由表、系统栏样式
  app_router.dart                composition root：路由表
  core/
    theme/                       设计令牌、主题、主题持久化、ThemeViewModel
    utils/                       纯工具（字节格式化）
    widgets/                     全局通用组件（Ok* 组件库）
  features/installer/
    data/                        Channel 数据源、DTO、仓库实现
    domain/                      实体、仓库接口、领域异常
    presentation/                页面、ViewModel、失败文案映射、特性组件
test/                            与 lib/ 镜像的单元测试
android/app/src/main/kotlin/com/xapkinstaller/xapk_installer/
  MainActivity.kt             通道注册、SAF 选文件、生命周期
  Axml.kt                     二进制 AndroidManifest.xml 解析
  XapkReader.kt               zip 扫描、split 分类、流式复制
  Installer.kt                PackageInstaller 多 APK 会话 + OBB 写入
  InstallResultReceiver.kt    安装结果广播（含确认弹窗跳转/重发）
```

`desktop-legacy/` 和 `legacy-kotlin-scaffold/` 是早期原型，未启用，可忽略。

## 构建 APK

推荐用仓库自带脚本 [tool/build.dart](tool/build.dart)：纯 Dart 实现，Windows / macOS / Linux
行为一致，编译后自动重命名产物、归集到 `dist/`、打印体积与 sha256。

```bash
dart run tool/build.dart                      # dist/XAPK-Installer-v1.0.1.apk
dart run tool/build.dart --debug              # 调试版（文件名带 -debug）
dart run tool/build.dart --split-per-abi      # 每个 ABI 一个包，文件名带架构
dart run tool/build.dart --label "新名字"      # 同时改应用显示名（AndroidManifest label）
dart run tool/build.dart --clean --install    # 先 clean，构建完直接 adb install -r
dart run tool/build.dart --help               # 全部参数
```

产物命名规则：`<名称>-v<版本>[-<abi>][-debug].apk`，默认名称由 `pubspec.yaml` 的 `name`
推导（`xapk_installer` → `XAPK-Installer`），版本来自 `pubspec.yaml` 的 `version`。
单包构建时还会额外写一份 `<名称>-latest.apk`，方便脚本固定路径安装。

也可以直接用 Flutter 原生命令：

```bash
flutter build apk --release     # build/app/outputs/flutter-apk/app-release.apk
flutter build apk --debug
flutter build apk --split-per-abi
```

安装到设备：

```bash
adb install -r dist/XAPK-Installer-latest.apk
```

## Release 签名

release 用项目自己的 keystore 签名，签名材料不进仓库：

- `android/key.properties` —— 密钥库路径、别名与口令（已被 `android/.gitignore` 忽略）。
- `android/keystore/xapk-installer.jks` —— PKCS12 密钥库（`*.jks` 同样被忽略）。

`android/app/build.gradle.kts` 在构建 release 时读取 `android/key.properties`；文件缺失或字段
不全时构建直接失败并给出提示，不会悄悄退回 debug 签名。debug / profile 构建不受影响。

换机器或重新生成密钥库：

```bash
keytool -genkeypair -v \
  -keystore android/keystore/xapk-installer.jks \
  -alias xapk-installer -keyalg RSA -keysize 2048 -validity 10000 \
  -storetype PKCS12
```

然后按 `android/key.properties.example` 填好 `android/key.properties`。

> 妥善保存这份 keystore 和口令：一旦换签名，已安装的旧版本就无法覆盖升级。

验证产物签名：

```bash
apksigner verify --print-certs dist/XAPK-Installer-latest.apk
```
