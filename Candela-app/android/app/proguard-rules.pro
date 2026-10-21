# ============================================================
# Candela App — ProGuard / R8 Rules for Release Builds
# ============================================================

# --- Flutter Engine ---
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.embedding.** { *; }
-dontwarn io.flutter.**

# --- Dart/Kotlin interop ---
-keep class kotlin.** { *; }
-keep class kotlinx.** { *; }
-dontwarn kotlin.**
-dontwarn kotlinx.**

# --- Dio / OkHttp (network layer) ---
-keep class okhttp3.** { *; }
-keep class okio.** { *; }
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn javax.annotation.**

# --- Geolocator ---
-keep class com.baseflow.geolocator.** { *; }
-dontwarn com.baseflow.geolocator.**

# --- Mobile Scanner (Camera / ML Kit) ---
-keep class com.google.mlkit.** { *; }
-keep class dev.steenbakker.mobile_scanner.** { *; }
-dontwarn com.google.mlkit.**

# --- Google Fonts ---
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.android.gms.**

# --- SharedPreferences ---
-keep class androidx.datastore.** { *; }
-dontwarn androidx.datastore.**

# --- AndroidX / General ---
-keep class androidx.** { *; }
-dontwarn androidx.**

# --- Prevent stripping of Gson / JSON reflection used by plugins ---
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes InnerClasses
-keepattributes EnclosingMethod

# --- Keep R classes (resource references) ---
-keepclassmembers class **.R$* {
    public static <fields>;
}

# --- Prevent stripping of native methods ---
-keepclasseswithmembernames class * {
    native <methods>;
}
