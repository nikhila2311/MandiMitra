# R8 keep rules for the release build (Module 11).

# flutter_local_notifications stores scheduled notifications with Gson (TypeToken generics).
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken

# Firebase Messaging / Google sign-in (Credential Manager) are covered by their
# consumer rules; these silence optional-class warnings.
-dontwarn com.google.android.play.core.**
-dontwarn com.google.errorprone.annotations.**

# speech_to_text / flutter_tts talk to Android services by intent; keep their plugin classes.
-keep class com.csdcorp.speech_to_text.** { *; }
-keep class com.tundralabs.fluttertts.** { *; }

# Our MethodChannel host (TTS settings).
-keep class com.nikhila.mandimitra.MainActivity { *; }
