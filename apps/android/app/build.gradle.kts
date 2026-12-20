plugins {
    id("com.android.application")
    kotlin("android")
    kotlin("plugin.compose")
}

android {
    namespace = "app.selah"
    compileSdk = 35

    defaultConfig {
        applicationId = "app.selah.android"
        minSdk = 26
        targetSdk = 35
        versionCode = 1
        versionName = "0.1.0"
    }

    buildTypes {
        release { isMinifyEnabled = false }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures { compose = true }

    // packages/{verses,backgrounds,tokens} become assets/{verses,backgrounds,tokens}: one source of truth shared with iOS.
    sourceSets["main"].assets.srcDir(rootDir.resolve("../../packages"))
    androidResources { ignoreAssetsPattern = "!tests:!scripts" }
}

kotlin { jvmToolchain(17) }

dependencies {
    implementation(project(":core"))
    implementation(platform("androidx.compose:compose-bom:2025.06.01"))
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
    implementation("androidx.compose.ui:ui")
    implementation("androidx.activity:activity-compose:1.10.1")
    implementation("androidx.glance:glance-appwidget:1.1.1")
    implementation("androidx.core:core-ktx:1.16.0")
    implementation("com.android.billingclient:billing:7.1.1")
}
