pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.0.1" apply false
    id("org.jetbrains.kotlin.android") version "2.3.20" apply false
}

include(":app")

// MEmu / LDPlayer run Flutter through Intel Houdini when ARM libs are packaged
// alongside x86_64, which ends in SIGSEGV during debug ("Starting debug" dies).
// Debug builds stay x86_64-only; release builds stay phone-native (ARM).
val releaseBuild =
    gradle.startParameter.taskNames.any {
        it.contains("Release", ignoreCase = true)
    }
gradle.beforeProject {
    if (releaseBuild) {
        setProperty("target-platform", "android-arm,android-arm64")
    } else {
        setProperty("target-platform", "android-x64")
    }
}
