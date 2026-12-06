# Preserve source lines & stack traces
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile

# App models
-keep class com.izuko.tv.model.** { *; }

# Media3 / ExoPlayer / OkHttp / Okio / Coil
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn javax.annotation.**
-dontwarn org.codehaus.mojo.animal_sniffer.**
-keepclassmembers class * {
    @androidx.annotation.Keep <methods>;
}
