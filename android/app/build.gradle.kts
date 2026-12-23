import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Debug and release use different application IDs. Each may opt into FCM
// independently. Builds without a matching configuration keep local alerts.
val pushVariants = listOf("debug", "profile", "release").filter {
    file("src/$it/google-services.json").isFile
}
if (pushVariants.isNotEmpty()) {
    apply(plugin = "com.google.gms.google-services")
    tasks.matching { it.name.startsWith("process") && it.name.endsWith("GoogleServices") }
        .configureEach {
            enabled = pushVariants.any { name.equals("process${it}GoogleServices", ignoreCase = true) }
        }
}

val releaseKeys = Properties()
val keyFile = rootProject.file("key.properties")
if (keyFile.isFile) keyFile.inputStream().use { releaseKeys.load(it) }

android {
    namespace = "com.example.smartbuddy_ro"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    // Plugin AARs can contain native libraries for ABIs omitted from this
    // Flutter build. Shipping those splits would advertise unsupported devices.
    providers.gradleProperty("target-platform").orNull?.let { platforms ->
        val selected = platforms.split(',').map { it.trim() }.toSet()
        val flutterAbis = mapOf("android-arm" to "armeabi-v7a", "android-arm64" to "arm64-v8a", "android-x64" to "x86_64")
        for ((platform, abi) in flutterAbis) {
            if (platform !in selected) packaging.jniLibs.excludes.add("lib/$abi/**")
        }
    }

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.example.smartbuddy_ro"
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
    }

    signingConfigs {
        if (keyFile.isFile) {
            create("upload") {
                storeFile = rootProject.file(releaseKeys.getProperty("storeFile"))
                storePassword = releaseKeys.getProperty("storePassword")
                keyAlias = releaseKeys.getProperty("keyAlias")
                keyPassword = releaseKeys.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("upload")
        }
    }
}

androidComponents {
    onVariants(selector().withBuildType("release")) { variant ->
        variant.applicationId.set("com.aaryainnovtech.happywashroom")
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
