# Flutter / plaginlar uchun R8 qoidalari
-keep class io.flutter.** { *; }
-dontwarn io.flutter.embedding.**

# flutter_local_notifications (Gson ishlatadi)
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keep class * extends com.google.gson.reflect.TypeToken
-keep,allowobfuscation,allowshrinking class com.google.gson.reflect.TypeToken
-keep,allowobfuscation,allowshrinking class * extends com.google.gson.reflect.TypeToken

# flutter_foreground_task
-keep class com.pravera.flutter_foreground_task.** { *; }

# Google Play Core (deferred components ishlatilmaydi)
-dontwarn com.google.android.play.core.**
