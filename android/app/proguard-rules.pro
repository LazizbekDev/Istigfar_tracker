# Flutter and plugin rules are added automatically by their Gradle plugins.
# flutter_local_notifications serialises scheduled notifications with Gson.
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.dexterous.** { *; }
-dontwarn com.google.android.play.core.**
