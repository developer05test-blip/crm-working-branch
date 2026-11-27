import java.util.Properties

val keyProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.sellxpert.sellxpert_flutter"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.sellxpert.sellxpert_flutter"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // One flavor per client, mirroring the RN app's productFlavors.
    // Add a client: new block here + android/app/src/<flavor>/res + env/<flavor>.json.
    flavorDimensions += "client"
    productFlavors {
        create("sellxpert") {
            dimension = "client"
            applicationId = "com.sellxpert.sellxpert_flutter"
        }
        create("ssr") {
            dimension = "client"
            applicationId = "com.shubhsankalp"
        }
        create("aadharprime") {
            dimension = "client"
            applicationId = "com.sellxpert.aadharprime"
        }
        create("gbg") {
            dimension = "client"
            applicationId = "com.sellexpert.gajbygaj"
        }
        create("realmaker") {
            dimension = "client"
            applicationId = "com.sellexpert.realMaker"
        }
        create("ppw") {
            dimension = "client"
            applicationId = "com.plotpropertywala"
        }
        create("impl") {
            dimension = "client"
            applicationId = "com.sellexpert.impl"
        }
        create("grahvirasat") {
            dimension = "client"
            applicationId = "com.sellxpert.grahvirasat"
        }
        create("soodone") {
            dimension = "client"
            applicationId = "com.sellxpert.soodone"
        }
        create("rajdhara") {
            dimension = "client"
            applicationId = "com.sellxpert.rajdhara"
        }
        create("dreamplus") {
            dimension = "client"
            applicationId = "com.dreampluss"
        }
        create("ipm") {
            dimension = "client"
            applicationId = "com.sellxpert.ipm"
        }
        create("ykr") {
            dimension = "client"
            applicationId = "com.sellexpert.ykr"
        }
        create("pancholi") {
            dimension = "client"
            applicationId = "com.sellxpert.pancholi"
        }
        create("shivardhan") {
            dimension = "client"
            applicationId = "com.sellxpert.shivardhan"
        }
        create("suryax") {
            dimension = "client"
            applicationId = "com.sellxpert.suryax"
        }
        create("bhumesh") {
            dimension = "client"
            applicationId = "com.sellxpert.bhumesh"
        }
    }

    signingConfigs {
        // Upload key for the Bhumesh Play Store app; secrets live in android/key.properties (git-ignored).
        if (keyProps.getProperty("bhumesh.storeFile") != null) {
            create("bhumesh") {
                storeFile = file(keyProps.getProperty("bhumesh.storeFile"))
                storePassword = keyProps.getProperty("bhumesh.storePassword")
                keyAlias = keyProps.getProperty("bhumesh.keyAlias")
                keyPassword = keyProps.getProperty("bhumesh.keyPassword")
            }
        }
    }

    buildTypes {
        debug {
            // Lets debug builds sit beside the signed RN / store apps of the same client.
            applicationIdSuffix = ".debug"
        }
        release {
            // Signing is chosen per flavor (see productFlavors.configureEach below).
        }
    }

    // Bhumesh release is signed with its upload key; other flavors still use the debug keys
    // so `flutter run --release` works.
    productFlavors.configureEach {
        signingConfig = signingConfigs.findByName(if (name == "bhumesh") "bhumesh" else "debug")
            ?: signingConfigs.getByName("debug")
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
