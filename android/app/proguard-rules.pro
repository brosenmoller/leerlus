# flutter_local_notifications uses Gson, which needs generic signatures at
# runtime. Without these rules R8 strips them and zonedSchedule fails with
# "Missing type parameter" in release builds.
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes InnerClasses,EnclosingMethod
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keep public class * implements java.lang.reflect.Type
-keep class com.dexterous.** { *; }
