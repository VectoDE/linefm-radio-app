# R8 rules of the app (release: isMinifyEnabled + isShrinkResources).
#
# Flutter and the plugins ship their own consumer rules. This file only holds
# what is needed on top of that:
# - audio_service: the service/receiver are bound by name through the manifest
#   and by the system (Android Auto, MediaBrowserService).
# - flutter_chrome_cast: OPTIONS_PROVIDER_CLASS_NAME in the manifest is a
#   string that the Cast framework loads by reflection.
# Resources that are only loaded by name (notification icon, Android Auto
# station logos) are protected by res/raw/keep.xml.
-keep class com.ryanheise.audioservice.** { *; }
-keep class com.felnanuke.google_cast.** { *; }
-dontwarn com.google.android.play.core.**
