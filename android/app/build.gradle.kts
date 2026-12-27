import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

android {
    namespace = "com.pujanggapos.pujangga_pos"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.pujanggapos.pujangga_pos"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            val storeFilePath = keystoreProperties.getProperty("storeFile")
            if (!storeFilePath.isNullOrBlank()) {
                storeFile = file(storeFilePath)
            }
            storePassword = keystoreProperties.getProperty("storePassword")
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
        }
    }

    buildTypes {
        debug {
            applicationIdSuffix = if (
                providers.environmentVariable("PUJANGGA_STOCK_BARCODE_E2E").orNull == "1"
            ) ".issue164e2e" else if (
                providers.environmentVariable("PUJANGGA_STOCK_DETAIL_E2E").orNull == "1"
            ) ".issue160e2e" else if (
                providers.environmentVariable("PUJANGGA_STOCK_THEME_E2E").orNull == "1"
            ) ".issue159e2e" else if (
                providers.environmentVariable("PUJANGGA_SETTINGS_E2E").orNull == "1"
            ) ".issue103e2e" else if (
                providers.environmentVariable("PUJANGGA_SET_BALANCE_E2E").orNull == "1"
            ) ".issue101e2e" else if (
                providers.environmentVariable("PUJANGGA_CANCELLATION_E2E").orNull == "1"
            ) ".issue97e2e" else if (
                providers.environmentVariable("PUJANGGA_REPORT_E2E").orNull == "1"
            ) ".pr94e2e" else if (
                providers.environmentVariable("PUJANGGA_PROFIT_BREAKDOWN_E2E").orNull == "1"
            ) ".issue167e2e" else if (
                providers.environmentVariable("PUJANGGA_WHOLESALE_E2E").orNull == "1"
            ) ".pr87e2e" else if (
                providers.environmentVariable("PUJANGGA_NEGATIVE_STOCK_E2E").orNull == "1"
            ) ".pr74e2e" else if (
                providers.environmentVariable("PUJANGGA_CURRENCY_LOCK_E2E").orNull == "1"
            ) ".pr83e2e" else if (
                providers.environmentVariable("PUJANGGA_SCALED_E2E").orNull == "1"
            ) ".pr82e2e" else if (
                providers.environmentVariable("PUJANGGA_BACKUP_CONTRACT_E2E").orNull == "1"
            ) ".pr81e2e" else if (
                providers.environmentVariable("PUJANGGA_FINITE_E2E").orNull == "1"
            ) ".pr80e2e" else if (
                providers.environmentVariable("PUJANGGA_RECOVERY_E2E").orNull == "1"
            ) ".issue56e2e" else if (
                providers.environmentVariable("PUJANGGA_RECEIPT_E2E").orNull == "1"
            ) ".issue55e2e" else if (
                providers.environmentVariable("PUJANGGA_TAX_E2E").orNull == "1"
            ) ".pr67e2e" else if (
                providers.environmentVariable("PUJANGGA_SALARY_E2E").orNull == "1"
            ) ".pr66e2e" else if (
                providers.environmentVariable("PUJANGGA_ENCRYPTION_E2E").orNull == "1"
            ) ".pr65e2e" else if (
                providers.environmentVariable("PUJANGGA_RESTORE_LIMITS_E2E").orNull == "1"
            ) ".pr64e2e" else if (
                providers.environmentVariable("PUJANGGA_CURRENCY_E2E").orNull == "1"
            ) ".pr63e2e" else if (
                providers.environmentVariable("PUJANGGA_RESTORE_E2E").orNull == "1"
            ) ".pr62e2e" else if (
                providers.environmentVariable("PUJANGGA_DATASET_E2E").orNull == "1"
            ) ".pr61e2e" else if (
                providers.environmentVariable("PUJANGGA_BACKUP_E2E").orNull == "1"
            ) ".pr60e2e" else if (
                providers.environmentVariable("PUJANGGA_CACHE_REVISIONS_E2E").orNull == "1"
            ) ".issue77e2e" else ".debug"
            versionNameSuffix = "-debug"
        }
        release {
            signingConfig = signingConfigs.getByName("release")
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
