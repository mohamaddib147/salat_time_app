# Room instantiates WorkManager's generated database by reflection at startup.
-keep class androidx.work.impl.WorkDatabase_Impl {
    public <init>();
}

# The notification plugin reads its cancellation cache through Gson TypeToken.
-keepattributes Signature
-keep,allowobfuscation class com.google.gson.reflect.TypeToken
-keep,allowobfuscation class * extends com.google.gson.reflect.TypeToken
