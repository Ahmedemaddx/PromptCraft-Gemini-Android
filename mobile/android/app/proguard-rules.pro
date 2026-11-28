# Preserve generics, annotations, and Kotlin metadata for JSON / reflection
-keepattributes *Annotation*, Signature, InnerClasses, EnclosingMethod

# Keep Flutter engine, wrapper, plugins & native MethodChannel
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class com.byteahmed.promptcraft.** { *; }

# Flutter deferred components optional Google Play Core references (safe without legacy play:core 1.10.3)
-dontwarn com.google.android.play.core.**
-keep class com.google.android.play.core.** { *; }

# UCrop (image_cropper) + OkHttp / Okio / TLS optional providers
-dontwarn com.yalantis.ucrop.**
-keep class com.yalantis.ucrop.** { *; }
-keep interface com.yalantis.ucrop.** { *; }
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**

# Flutter Secure Storage v10+ / AndroidX Security / DataStore / Tink
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keepclassmembers class com.it_nomads.fluttersecurestorage.** { *; }
-keep class androidx.security.crypto.** { *; }
-keep class androidx.datastore.** { *; }
-dontwarn com.google.crypto.tink.**
-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**
-dontwarn org.codehaus.mojo.animal_sniffer.**
-dontwarn org.slf4j.**
-dontwarn com.google.android.gms.**

# Receive Sharing Intent (Gson serialization) & Flutter Image Compress
-keep class com.kasem.receive_sharing_intent.** { *; }
-keep class com.fluttercandies.flutter_image_compress.** { *; }
-dontwarn com.kasem.receive_sharing_intent.**
-dontwarn com.fluttercandies.flutter_image_compress.**
-dontwarn com.google.gson.**
