# XAPK 安装器

在 Android 手机上直接把 `.xapk` 装成本机应用：解析分包，用系统 `PackageInstaller` 一次性
提交全部原始 split APK（**不重新签名**），装完把 `.obb` 写到 `Android/obb/<包名>/`。

因为签名不变，所以可以覆盖官方版本安装、后续也能用官方渠道更新——这是“合并成单个 apk”
做不到的（合并必须重签临时密钥，会触发 `INSTALL_FAILED_UPDATE_INCOMPATIBLE`）。

功能：选取 `.xapk` → 分组展示基础包 / 架构 ABI / 屏幕密度 / 语言资源 / 功能模块（含图标、
体积、已装版本对比）→ 一键安装并显示进度 → 可选写入 OBB → 直接打开应用；失败时显示系统
原始状态码，日志面板可复制。

## 开发环境

| 依赖 | 版本 |
| --- | --- |
| Flutter | 3.50+（Dart 3.14+） |
| JDK | 17+ |
| Android SDK | Platform 36 / Build-Tools 36 |
| 设备 | Android 8.0+（minSdk 26），需开启 USB 调试 |

```bash
flutter pub get
flutter devices                 # 确认已连上模拟器/真机
flutter run                     # 热重载调试
adb logcat -s XapkInstaller:D   # 原生侧日志
```

代码结构：

```
lib/main.dart                 入口
lib/src/theme.dart            深色琥珀主题
lib/src/models.dart           Inspection / SplitPart / ObbPart
lib/src/engine.dart           MethodChannel + EventChannel 封装
lib/src/home_page.dart        界面与安装状态机
android/app/src/main/kotlin/com/xapkinstaller/xapk_installer/
  MainActivity.kt             通道注册、SAF 选文件、生命周期
  Axml.kt                     二进制 AndroidManifest.xml 解析
  XapkReader.kt               zip 扫描、split 分类、流式复制
  Installer.kt                PackageInstaller 多 APK 会话 + OBB 写入
  InstallResultReceiver.kt    安装结果广播（含确认弹窗跳转/重发）
```

`desktop-legacy/` 和 `legacy-kotlin-scaffold/` 是早期原型，未启用，可忽略。

## 构建 APK

```bash
flutter build apk --release     # 产物：build/app/outputs/flutter-apk/app-release.apk
flutter build apk --debug       # 调试版：.../app-debug.apk
flutter build apk --split-per-abi   # 按 ABI 拆分，体积更小
```

安装到设备：

```bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

> release 目前复用 debug 签名（见 `android/app/build.gradle.kts`）。要对外分发请换成自己的
> keystore，否则别人装不上你的后续版本。
