# The shell of an app that uses no optional device feature. The app tool picks
# it when the library names no class but these, so a class that every page needs
# belongs here. build-android-dex.sh reads the names from the lines below.
-keep class ir.salamlang.host.Access { *; }
-keep class ir.salamlang.host.Files { *; }
-keep class ir.salamlang.host.Host { *; }
-keep class ir.salamlang.host.Media { *; }
-keep class ir.salamlang.host.Web { *; }
-keepclasseswithmembernames,includedescriptorclasses class ir.salamlang.** {
    native <methods>;
}
-keepattributes SourceFile,LineNumberTable
