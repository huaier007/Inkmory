# PDFBox's optional JPX image decoder is not needed for text extraction.
# The app does not perform OCR or decode JPEG 2000 PDF images.
-dontwarn com.gemalto.jp2.JP2Decoder

# ML Kit brings WorkManager/Room 2.2.5. Its generated database is instantiated
# reflectively; the old consumer rule keeps the class but not its constructor
# under R8 full mode. Retain the entry point needed during process startup.
-keep class androidx.work.impl.WorkDatabase_Impl {
    public <init>();
}

# ML Kit component registrars are named in manifest metadata and instantiated
# reflectively by Firebase's component discovery, before our activity starts.
-keep class * implements com.google.firebase.components.ComponentRegistrar {
    public <init>();
}

# ML Kit 19.0.0's Random implementations guard setSeed with fields set only after
# super(). Android's Random constructor calls setSeed virtually. Preserve that
# initial false value instead of allowing R8 to fold the guard to true.
-keep class com.google.android.gms.internal.mlkit_vision_digital_ink.** extends java.util.Random { *; }
