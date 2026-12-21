/* Shared by salam_host.m and the feature files. They are one source file in a
 * build with Xcode (features.m includes them all). With SALAM_HOST_SPLIT=1 each
 * optional feature is an object of its own, see tools/bash/build-ios-pack.sh. */
#ifndef SALAM_HOST_IOS_H
#define SALAM_HOST_IOS_H

#import <UIKit/UIKit.h>
#import <CoreGraphics/CoreGraphics.h>
#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <CoreLocation/CoreLocation.h>
#import <PhotosUI/PhotosUI.h>
#import <UserNotifications/UserNotifications.h>
#import <Security/Security.h>
#import <Network/Network.h>
#import <LocalAuthentication/LocalAuthentication.h>
#if SALAM_HOST_CONTACTS
#import <Contacts/Contacts.h>
#endif
#if SALAM_HOST_BLUETOOTH
#import <CoreBluetooth/CoreBluetooth.h>
#endif
#include <sys/utsname.h>
#include <execinfo.h>
#include <fcntl.h>
#include <pthread.h>
#include <signal.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "../common/salam_host_common.h"

#define run_main_sync salam_ios_main_sync
#define top_controller salam_ios_top_controller
void run_main_sync(void (^fn)(void));
/* feature_transfer.m: iOS woke the app for its background downloads; done must be called once. */
void salam_host_transfer_events(NSString *identifier, void (^done)(void));
UIViewController *top_controller(void);

/* The state of a permission as salam_host_perm_state gives it, or -1 when the
 * app is built without the feature. ask shows the system dialog. */
int salam_ios_contacts_perm(int ask);
int salam_ios_bluetooth_perm(int ask);

/* feature_audio.m: whether capture or playback runs, and sets the audio session up for them again. */
int salam_ios_audio_running(void);
void salam_ios_audio_session(void);

/* 1 while a dictation engine of device.speech holds the audio session; 0 when the app is built without it. */
int salam_ios_speech_running(void);

/* 1 when the app is built with media elements (feature_media.m), whose players need the audio session. */
int salam_ios_media_built(void);

/* Whether a session of device.mediasession runs; 0 when the app is built without it. */
int salam_ios_session_running(void);

/* Posted on the main thread when a session starts or stops, so players can check whether they may go on. */
#define SALAM_IOS_SESSION_CHANGED @"SalamSessionChanged"

/* Keeps the link of a shortcut of the app icon. launch is 1 when the shortcut
 * started the app. NO when there is none or the app has no use for it. */
BOOL salam_ios_shortcut(UIApplicationShortcutItem *item, int launch);

#endif
