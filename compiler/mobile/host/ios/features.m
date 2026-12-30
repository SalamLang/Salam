/* One #include line per device feature (see docs/design/DEVICE_APIS.md). The
 * features below the #if are optional: each has a -D switch, and with
 * SALAM_HOST_SPLIT=1 each is compiled on its own. */
#include "feature_audio.m"
#include "feature_location.m"
#include "feature_geocode.m"
#if !SALAM_HOST_SPLIT
#include "feature_authsession.m"
#include "feature_bluetooth.m"
#include "feature_calendar.m"
#include "feature_camera.m"
#include "feature_contacts.m"
#include "feature_files.m"
#include "feature_gamepad.m"
#include "feature_haptic.m"
#include "feature_keystore.m"
#include "feature_launcher.m"
#include "feature_media.m"
#include "feature_midi.m"
#include "feature_nfc.m"
#include "feature_print.m"
#include "feature_sensor.m"
#include "feature_session.m"
#include "feature_speech.m"
#include "feature_system.m"
#include "feature_transfer.m"
#endif
