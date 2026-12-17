#ifndef SALAM_HOST_JNI_H
#define SALAM_HOST_JNI_H

#include <jni.h>

JNIEnv *salam_jni_env(int *attached);
void salam_jni_done(int attached);
jclass salam_jni_class(JNIEnv *env, const char *name);
jstring salam_jni_str(JNIEnv *env, const char *s);
char *salam_jni_utf8(JNIEnv *env, jstring s);
void salam_host_device_changed(int kind);

#endif
