import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing material lives outside version control: android/key.properties points at a
// keystore that android/.gitignore excludes. Reading it here instead of hard-coding paths keeps
// debug builds working on a fresh clone or a CI machine without the key, while a release build
// never silently falls back to the debug key (that would poison every future update).
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties().apply {
    if (keystorePropertiesFile.exists()) {
        keystorePropertiesFile.inputStream().use { load(it) }
    }
}
val requiredKeystoreKeys = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
val missingKeystoreKeys = requiredKeystoreKeys.filter { keystoreProperties.getProperty(it).isNullOrBlank() }
val releaseKeystoreFile = keystoreProperties.getProperty("storeFile")
    ?.trim()
    ?.takeIf { it.isNotEmpty() }
    ?.let { rootProject.file(it) }
val hasReleaseKeystore = missingKeystoreKeys.isEmpty() && releaseKeystoreFile?.exists() == true
// Explains what to fix instead of letting AGP fail with a missing-keystore stack trace.
val releaseSigningHint = when {
    !keystorePropertiesFile.exists() ->
        "请参考 android/key.properties.example 创建 android/key.properties。"
    missingKeystoreKeys.isNotEmpty() ->
        "android/key.properties 缺少或留空了 ${missingKeystoreKeys.joinToString("、")}。"
    else ->
        "android/key.properties 的 storeFile 指向的密钥库不存在：${releaseKeystoreFile?.path}。"
}

android {
    namespace = "com.xapkinstaller.xapk_installer"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.xapkinstaller.xapk_installer"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // 应用显示名走 manifest 占位符；tool/build.dart --label 会写 app/label.txt。
        val labelFile = providers.fileContents(
            rootProject.layout.projectDirectory.file("app/label.txt")
        ).asText.orNull
        manifestPlaceholders["appLabel"] =
            labelFile?.trim()?.takeIf { it.isNotEmpty() } ?: "XAPK 安装器"
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                // storeFile is resolved against android/, so key.properties can stay portable.
                storeFile = rootProject.file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            if (hasReleaseKeystore) {
                signingConfig = signingConfigs.getByName("release")
            }
        }
    }
}

// Fail loudly, and only for release artifacts, when the keystore is missing. Debug/profile builds
// stay usable on any machine that has no key.properties.
gradle.taskGraph.whenReady {
    val buildsRelease = allTasks.any { task ->
        task.name == "assembleRelease" || task.name == "bundleRelease" ||
            task.name.startsWith("package") && task.name.endsWith("Release")
    }
    if (buildsRelease && !hasReleaseKeystore) {
        throw GradleException(
            "release 构建需要使用项目自己的签名。$releaseSigningHint" +
                "只做本地试装可改用 flutter build apk --debug。"
        )
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
