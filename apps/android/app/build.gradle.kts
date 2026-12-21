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

    // Blank (the default) keeps online extras off. Set in gradle.properties or ~/.gradle/gradle.properties; see infra/README.md.
    val stagingExtras = providers.gradleProperty("selahExtrasStagingUrl").orElse("").get()
    val productionExtras = providers.gradleProperty("selahExtrasProductionUrl").orElse("").get()

    // Web client ID from Google Cloud Console (OAuth). Blank hides Google sign-in. Set in ~/.gradle/gradle.properties.
    val googleClientId = providers.gradleProperty("selahGoogleClientId").orElse("").get()
    defaultConfig { buildConfigField("String", "GOOGLE_CLIENT_ID", "\"$googleClientId\"") }

    // Release signing is optional: it is applied only when a keystore is supplied
    // (SELAH_KEYSTORE_PATH etc. as env vars or Gradle properties).
    fun secret(name: String): String? = (findProperty(name) as String?) ?: System.getenv(name)
    val keystorePath = secret("SELAH_KEYSTORE_PATH")
    if (keystorePath != null) {
        signingConfigs.create("release") {
            storeFile = file(keystorePath)
            storePassword = secret("SELAH_KEYSTORE_PASSWORD")
            keyAlias = secret("SELAH_KEY_ALIAS")
            keyPassword = secret("SELAH_KEY_PASSWORD")
        }
    }

    buildTypes {
        debug { buildConfigField("String", "EXTRAS_BASE_URL", "\"$stagingExtras\"") }
        release {
            isMinifyEnabled = false
            signingConfigs.findByName("release")?.let { signingConfig = it }
            buildConfigField("String", "EXTRAS_BASE_URL", "\"$productionExtras\"")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures { compose = true; buildConfig = true }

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
    implementation("androidx.credentials:credentials:1.5.0")
    implementation("androidx.credentials:credentials-play-services-auth:1.5.0")
    implementation("com.google.android.libraries.identity.googleid:googleid:1.1.1")
}
