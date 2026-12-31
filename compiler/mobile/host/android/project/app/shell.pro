# The C host finds these classes and members by name through JNI, the manifest
# names some of them, and Widgets.kt looks widget classes up by name.
-keep class ir.salamlang.** { *; }
-keepattributes SourceFile,LineNumberTable
