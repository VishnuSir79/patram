import java.util.Properties

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val uploadSigningProperties = Properties()
val uploadSigningPropertiesFile = rootProject.file("key.properties")
if (uploadSigningPropertiesFile.isFile) {
    uploadSigningPropertiesFile.inputStream().use(uploadSigningProperties::load)
}

fun uploadSigningValue(property: String, environment: String): String? {
    return uploadSigningProperties
        .getProperty(property)
        ?.trim()
        ?.takeIf(String::isNotEmpty)
        ?: System.getenv(environment)?.trim()?.takeIf(String::isNotEmpty)
}

val uploadStoreFile = uploadSigningValue("storeFile", "PATRAM_UPLOAD_STORE_FILE")
val uploadStorePassword =
    uploadSigningValue("storePassword", "PATRAM_UPLOAD_STORE_PASSWORD")
val uploadKeyAlias = uploadSigningValue("keyAlias", "PATRAM_UPLOAD_KEY_ALIAS")
val uploadKeyPassword =
    uploadSigningValue("keyPassword", "PATRAM_UPLOAD_KEY_PASSWORD")
val uploadSigningValues = listOf(
    uploadStoreFile,
    uploadStorePassword,
    uploadKeyAlias,
    uploadKeyPassword,
)
val uploadSigningConfigured = uploadSigningValues.all { it != null }
check(uploadSigningValues.all { it == null } || uploadSigningConfigured) {
    "Patram upload signing is partially configured. Provide all four signing values."
}

android {
    namespace = "in.patram.app"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "in.patram.app"
        minSdk = 29
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (uploadSigningConfigured) {
            create("release") {
                storeFile = rootProject.file(requireNotNull(uploadStoreFile))
                storePassword = requireNotNull(uploadStorePassword)
                keyAlias = requireNotNull(uploadKeyAlias)
                keyPassword = requireNotNull(uploadKeyPassword)
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            if (uploadSigningConfigured) {
                signingConfig = signingConfigs.getByName("release")
            }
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

dependencies {
    implementation("androidx.appcompat:appcompat:1.7.1")
    implementation("org.opencv:opencv:4.13.0")
    implementation("com.google.mlkit:text-recognition:16.0.1")
    implementation("com.google.mlkit:text-recognition-devanagari:16.0.1")
    implementation("com.tom-roush:pdfbox-android:2.0.27.0")
}
