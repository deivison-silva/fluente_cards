# ML Kit (and Firebase components) create their registrars by reflection,
# through the no-argument constructor listed in the manifest. R8 full mode
# drops constructors nothing calls directly, which leaves ML Kit
# uninitialised: the translation plugin then fails to attach and every call
# ends in MissingPluginException.
-keep class * implements com.google.firebase.components.ComponentRegistrar {
    public <init>();
}
