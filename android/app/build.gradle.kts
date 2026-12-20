import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// release 签名材料放在仓库外（默认 ~/.yayaji/keystore.properties），
// 密码不进仓库、不进 APK；路径可用 -PkeystoreProperties=... 覆盖。
val keystorePropertiesFile = file(
    (project.findProperty("keystoreProperties") as String?)
        ?: "${System.getProperty("user.home")}/.yayaji/keystore.properties",
)
val keystoreProperties = Properties().apply {
    if (keystorePropertiesFile.exists()) {
        keystorePropertiesFile.inputStream().use { load(it) }
    }
}

android {
    namespace = "site.foxzzz.yayaji"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    signingConfigs {
        create("release") {
            if (!keystorePropertiesFile.exists()) {
                throw GradleException(
                    "缺少 release 签名配置：${keystorePropertiesFile.absolutePath}。" +
                        "请按 真机验收清单.md 的「release 签名」一节创建 keystore 与 properties 文件。",
                )
            }
            storeFile = file(keystoreProperties.getProperty("storeFile"))
            storePassword = keystoreProperties.getProperty("storePassword")
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
        }
    }

    defaultConfig {
        applicationId = "site.foxzzz.yayaji"
        minSdk = flutter.minSdkVersion
        targetSdk = 36
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            // 正式包开启代码压缩与资源裁剪；插件需要的 keep 规则在 proguard-rules.pro。
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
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

// 版本号只在 pubspec.yaml 里写一次。打包前用 Flutter SDK 自带的 dart
// 重新生成 lib/core/version_gen.dart，避免改了 pubspec 忘记同步常量，
// 导致「关于」页、备份 manifest 与安装包版本对不上。
val projectRootDir = rootProject.projectDir.parentFile
val flutterSdkDir: String? = Properties().apply {
    val properties = rootProject.file("local.properties")
    if (properties.exists()) properties.inputStream().use { load(it) }
}.getProperty("flutter.sdk")

val generateVersionConst by tasks.registering(Exec::class) {
    workingDir = projectRootDir
    commandLine("$flutterSdkDir/bin/dart", "run", "tool/gen_version.dart")
}

tasks.named("preBuild").configure {
    dependsOn(generateVersionConst)
}
