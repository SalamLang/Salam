/* The check behind @available, for an app linked by Salam without Xcode. clang
 * calls __isPlatformVersionAtLeast, which is normally in the runtime library
 * that comes with Xcode. Only the objects of tools/bash/build-ios-pack.sh use
 * this one. */

#import <Foundation/Foundation.h>

int32_t __isPlatformVersionAtLeast(uint32_t platform, uint32_t major, uint32_t minor, uint32_t patch);

int32_t __isPlatformVersionAtLeast(uint32_t platform, uint32_t major, uint32_t minor, uint32_t patch)
{
    (void)platform;
    NSOperatingSystemVersion want = { major, minor, patch };
    return [NSProcessInfo.processInfo isOperatingSystemAtLeastVersion:want];
}
