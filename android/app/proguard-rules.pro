# flutter_local_notifications persists scheduled notifications with Gson, which
# needs generic signatures at runtime. Without these rules R8 strips them in
# release builds and zonedSchedule fails with "Missing type parameter" — the
# daily reminder then silently never fires. The plugin ships no consumer rules.
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes InnerClasses,EnclosingMethod
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keep public class * implements java.lang.reflect.Type
-keep class com.dexterous.** { *; }
