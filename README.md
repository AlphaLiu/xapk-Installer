# XAPK 安装器（Flutter + Kotlin）

在 Android 手机上直接把 `.xapk` 装成本机应用：解析分包、用系统 `PackageInstaller`
一次性提交全部 APK，安装完成后把 `.obb` 写到 `Android/obb/<包名>/`。

## 为什么不是“合并成一个 apk”

把 XAPK 合并成单 APK 必须重新签名（用临时密钥），结果：

- 无法覆盖已安装的官方版本（签名不一致 → `INSTALL_FAILED_UPDATE_INCOMPATIBLE`）；
- 部分应用会因为有签名/完整性校验而异常。

本应用**不做合并**，原样提交原始 split APK，系统按同一签名安装，因此可以正常覆盖升级、
后续也能用官方渠道更新。

## 功能

- 通过系统文件选择器选取 `.xapk`（也支持 `.apk`、`.apks` 里单个 base 包的解析显示）
- 解析 `manifest.json`，并用 base APK 的二进制 `AndroidManifest.xml` 补全包名/版本/`minSdk`
- 按 基础包 / 架构 ABI / 屏幕密度 / 语言资源 / 功能模块 分组展示，含图标、大小、总数
- 已安装检测 + 覆盖升级提示（版本对比）
- 多 APK 安装会话，安装进度（解包 → 写会话 → 等待确认 → 系统结果）
- OBB 数据包写入（安装时一并写 / 安装后补写）
- 权限面板：安装未知应用、所有文件访问权限，一键跳转系统设置
- 实时运行日志，失败原因直接显示（例如 ABI 不匹配）

## 权限说明

| 权限 | 用途 |
| --- | --- |
| `REQUEST_INSTALL_PACKAGES` | 调用系统安装器 |
| `MANAGE_EXTERNAL_STORAGE` | 仅用于把 OBB 写入 `Android/obb`（侧载应用，上架商店需说明/替代方案） |
| `READ_EXTERNAL_STORAGE`(≤32) | 老系统读取文件 |
| `QUERY_ALL_PACKAGES` | 判断是否已安装、读取版本号 |

## 构建

依赖：Flutter 3.50+、Android SDK 36、JDK 17+。首次构建需要能访问 Maven/Gradle 仓库。

```bash
flutter pub get
flutter build apk --release    # 产物：build/app/outputs/flutter-apk/app-release.apk
flutter build apk --debug      # 调试版
```

安装到设备：

```bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

> 默认 release 用 debug 签名（见 `android/app/build.gradle.kts`）。要分发请换成自己的
> keystore，否则他人无法覆盖安装你后续的版本。

## 使用

1. 打开应用 → “选择 XAPK 文件” → 选中文件（首次会跳系统文件选择器）
2. 检查包名、版本、分包列表和 OBB
3. 点“安装到设备”（已安装时显示“覆盖安装”）
4. 在系统确认弹窗点“安装/更新”；成功后可直接“打开应用”

## 已验证场景

- 单 APK 的 XAPK：`com.example.testing_app` 1.0.0 → 覆盖安装成功（`INSTALL_SUCCEEDED`）
- 含 OBB：5 MB `main.1.<pkg>.obb` 成功写入 `/sdcard/Android/obb/<pkg>/`
- 多分包 XAPK：`tw.com.bookwalker` 2.9.6（4 个 split）解析正确；在 x86_64 模拟器上安装
  失败并提示“与当前设备不兼容”，属样本只有 armeabi-v7a 所致（见下）

## 安装失败排查

失败时会显示系统原始状态码，日志面板可以「复制」把整段日志发出来。常见几类：

| 提示 | 含义 | 处理 |
| --- | --- | --- |
| `安装被取消（ABORTED 3）：INSTALL_FAILED_ABORTED: User rejected permissions` | 系统确认弹窗被取消，或弹窗没能正常弹出就被系统判为拒绝 | ①再点一次「再试一次」；②在系统设置里允许本应用「显示弹出界面 / 后台弹出界面」；③安装过程中不要切走或息屏（1.0.1 起安装时会自动保持屏幕常亮） |
| `被系统阻止（BLOCKED 4）` | Play 保护 / 设备管理策略拦截 | 关闭 Play 保护的拦截或换设备 |
| `与已安装版本冲突（CONFLICT 5）` | 签名不一致（官方包 vs 修改包） | 卸载原应用后重装（会丢数据） |
| `与当前设备不兼容（INCOMPATIBLE 6）` | XAPK 里没有本机 ABI 的分包 | 换带对应架构的 XAPK，或用真机 |

如果弹窗一闪而过、或根本没出现，说明系统拦截了后台拉起 Activity：

- 小米/Redmi：设置 → 应用设置 → XAPK 安装器 → **其他权限 → 显示弹出界面**（MIUI/HyperOS 叫「后台弹出界面」）
- 华为/荣耀：应用启动管理 → 关闭自动管理，允许自启动 + 关联启动
- OPPO/vivo/一加：允许后台弹窗 / 自启动

## 已知限制

- 设备必须支持该 XAPK 内的 ABI。只有 `arm64-v8a`/`armeabi-v7a` 分包的应用无法装在
  x86/x86_64 模拟器上，请在真机验证。
- 不含 Play 分发的额外资源（如 Asset Delivery 动态包），XAPK 里没有就装不了。
- 目标 Android 14+ 对 `Android/obb` 写入限制更严，本应用依赖 `MANAGE_EXTERNAL_STORAGE`。

## 目录结构

```
lib/main.dart                 入口
lib/src/theme.dart            深色琥珀主题
lib/src/models.dart           Inspection / SplitPart / ObbPart
lib/src/engine.dart           MethodChannel / EventChannel 封装
lib/src/home_page.dart        全部界面与状态机
android/app/src/main/kotlin/com/xapkinstaller/xapk_installer/
  MainActivity.kt             通道注册、SAF 选择、生命周期
  Axml.kt                     二进制 AndroidManifest 解析
  XapkReader.kt               zip 扫描、split 分类、IO 复制
  Installer.kt                PackageInstaller 会话 + OBB 写入 + 启动应用
  InstallResultReceiver.kt    安装结果广播（含弹窗跳转）
desktop-legacy/               早期的 Electron + Java(APKEditor) 转换器实验，未启用
legacy-kotlin-scaffold/       早期 Kotlin 脚手架，未启用
```
