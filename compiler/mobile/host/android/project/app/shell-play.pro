# The shell of a game: sound, vibration, sensors, gamepads and Bluetooth, added
# to shell-core.pro. An app gets the smallest shell that has every class its
# library names, so a class that few games need makes the others larger.
-keep class ir.salamlang.host.Audio { *; }
-keep class ir.salamlang.host.Ble { *; }
-keep class ir.salamlang.host.BleServer { *; }
-keep class ir.salamlang.host.Gamepads { *; }
-keep class ir.salamlang.host.Haptic { *; }
-keep class ir.salamlang.host.Rfcomm { *; }
-keep class ir.salamlang.host.Screen { *; }
-keep class ir.salamlang.host.Sensors { *; }
