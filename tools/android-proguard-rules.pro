# R8 keep rules of the release build. android/ is gitignored, so
# tools/post-create-android.sh copies this file to android/app/, where Flutter's
# Gradle plugin picks it up. The plugins ship their own rules; add one here only
# for a class that is loaded by name and that no library protects.

# Room creates the generated databases by reflection, through their no-argument
# constructor. The Room version WorkManager brings only keeps the class name, and
# R8 removes the constructor: the app then crashes at startup, in
# androidx.startup.InitializationProvider (v1.0.0-rc144).
-keep class * extends androidx.room.RoomDatabase { <init>(); }
