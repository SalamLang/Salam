# The shell of an everyday app: camera, location, secure storage, sign-in, links
# to other apps and the state of the device, added to shell-core.pro.
-keep class ir.salamlang.host.AuthSession { *; }
-keep class ir.salamlang.host.Camera { *; }
-keep class ir.salamlang.host.Geocode { *; }
-keep class ir.salamlang.host.Haptic { *; }
-keep class ir.salamlang.host.Keystore { *; }
-keep class ir.salamlang.host.Launcher { *; }
-keep class ir.salamlang.host.LocationService { *; }
-keep class ir.salamlang.host.LocationWatch { *; }
-keep class ir.salamlang.host.Screen { *; }
-keep class ir.salamlang.host.SystemState { *; }
