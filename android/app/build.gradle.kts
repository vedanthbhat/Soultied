import groovy.json.JsonSlurper

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

// the website's own Firebase settings (firebase-applet-config.json), and, once Android has been added to the project,
// its id and the web client Google sign-in needs (android/firebase-android.json)
@Suppress("UNCHECKED_CAST")
val web = JsonSlurper().parse(rootDir.resolve("../firebase-applet-config.json")) as Map<String, String>
@Suppress("UNCHECKED_CAST")
val droid = rootDir.resolve("firebase-android.json").let { if (it.exists()) JsonSlurper().parse(it) as Map<String, String> else emptyMap() }

android {
    namespace = "app.soultied.android"
    compileSdk = 36
    defaultConfig {
        applicationId = "app.soultied.android"
        minSdk = 28
        targetSdk = 36
        versionCode = 1
        versionName = "2.2"
        resValue("string", "fb_key", droid["apiKey"] ?: web["apiKey"]!!)
        resValue("string", "fb_project", web["projectId"]!!)
        resValue("string", "fb_app", droid["appId"] ?: web["appId"]!!)
        resValue("string", "fb_sender", web["messagingSenderId"]!!)
        resValue("string", "fb_bucket", web["storageBucket"]!!)
        resValue("string", "google_web_client", droid["webClientId"] ?: "")
    }
    // (one file for real phones, one for the pretend one)
    splits { abi { isEnable = true; reset(); include(*(System.getenv("SOULTIED_ABIS") ?: "arm64-v8a,x86_64").split(",").toTypedArray()); isUniversalApk = false } }
    buildFeatures { resValues = true }
    buildTypes {
        release { isMinifyEnabled = false; signingConfig = signingConfigs.getByName("debug") }
    }
    compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
    kotlin { jvmToolchain(21); compilerOptions { jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17) } }
    packaging { jniLibs { useLegacyPackaging = false } }
    // the font, the welcome's music and the pages' scripts are the same files the iPhone app carries
    sourceSets["main"].assets.srcDir(layout.buildDirectory.dir("came"))
}

val came = tasks.register<Copy>("came") {
    from("../../public/fonts/PixelifySans-Variable.ttf", "../../public/audio/night-in-venice.mp3", "../../public/plus-popcorn.png")
    from("../../native/Stream") { include("*.js") }
    from("../../native/SoultiedCore/Sources/SoultiedCore/Resources") { include("*.json") }
    into(layout.buildDirectory.dir("came"))
}
tasks.named("preBuild") { dependsOn(came) }

dependencies {
    implementation("androidx.activity:activity-ktx:1.11.0")
    implementation("androidx.core:core-ktx:1.17.0")
    implementation("androidx.browser:browser:1.9.0")
    implementation("androidx.webkit:webkit:1.14.0")
    implementation("androidx.credentials:credentials:1.5.0")
    implementation("androidx.credentials:credentials-play-services-auth:1.5.0")
    implementation("com.google.android.libraries.identity.googleid:googleid:1.1.1")
    implementation(platform("com.google.firebase:firebase-bom:34.6.0"))
    implementation("com.google.firebase:firebase-auth")
    implementation("com.google.firebase:firebase-firestore")
    implementation("com.google.firebase:firebase-messaging")
}
