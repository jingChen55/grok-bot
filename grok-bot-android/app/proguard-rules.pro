# Keep Kotlinx Serialization models for PC Gateway Protocol
-keepattributes *Annotation*, InnerClasses
-dontnote kotlinx.serialization.AnnotationsKt
-keepclassmembers class kotlinx.serialization.json.** {
    *** Companion;
}
-keepclasseswithmembers class * {
    public static kotlinx.serialization.KSerializer serializer();
}
-keep class com.grokbot.android.data.protocol.** { *; }
