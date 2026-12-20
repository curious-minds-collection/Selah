plugins {
    kotlin("jvm")
    kotlin("plugin.serialization")
}

kotlin { jvmToolchain(17) }

dependencies {
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.9.0")
    testImplementation(kotlin("test"))
}

tasks.test {
    useJUnitPlatform()
    // Shared data lives in packages/ at the repo root (golden fixture, verse text, tokens).
    systemProperty("selah.repoRoot", rootDir.resolve("../..").canonicalPath)
}
