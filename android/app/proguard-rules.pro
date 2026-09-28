# PDFBox's optional JPEG-2000 adapter is not bundled or used by Patram's
# lossless page-merge path.
-dontwarn com.gemalto.jp2.JP2Decoder
-dontwarn com.gemalto.jp2.JP2Encoder

# Firebase component discovery instantiates manifest-declared registrars by
# reflection. Preserve their no-argument constructors in minified releases.
-keepclassmembers class * implements com.google.firebase.components.ComponentRegistrar {
    public <init>();
}
