// audiofix: injected weakly into /usr/libexec/audiomxd on iPhone 7 / 7 Plus (D10/D11) running iPadOS 18.7.12 (22H390).
// Fixes two root causes without affecting VirtualAudio.plugin (15.8.8 D10 hardware config):
//   1. CarPlay -16713 1ms spin-loop in MediaExperience (FigRouteDiscoveryManager):
//      Adds "CarPlay" to com.apple.mediaexperience's EndpointManagerDenyList so CarPlayEndpointManager
//      is skipped cleanly instead of burning 100% CPU until RPCTimeout kills audiomxd.
//   2. VoiceProcessor call audio ("Hardware unknown! default config!" / "Route unknown!" / -15 dB downlink /
//      1 raw mic uplink):
//      iOS 18 libAudioDSP.dylib dropped D10/D11/D20 from its MGGetProductType()->hw_enum table (0x1b803c158)
//      and vp_hw switch (0x1b7df9ac8). Because libAudioDSP calls MGGetProductType via a dyld shared-cache
//      direct branch island (not a GOT slot), we seed libAudioDSP's writable cache (0x1f2feb754/758) with
//      hw_enum = 26 (D79AP, iPhone SE 2: same 4.7" 4-mic + stereo earpiece/speaker acoustics, vp_hw = 7)
//      and set com.apple.coreaudio vp_force_version = 5 so VoiceProcessor_v5 loads iPhone 7's native
//      /Library/Audio/Tunings/D10/VPV5/ tunings (symlinked d79-*.austrip -> d10-*.austrip).
//      VirtualAudio.plugin keeps seeing the real D10AP/iPhone9,1 identity.
// Disable by writing "off" to /private/var/db/audiofix.

#include <CoreFoundation/CoreFoundation.h>
#include <dlfcn.h>
#include <fcntl.h>
#include <mach-o/dyld.h>
#include <stdint.h>
#include <string.h>
#include <sys/sysctl.h>
#include <syslog.h>
#include <unistd.h>

// iPadOS 18.7.12 (22H390) libAudioDSP.dylib unslid addresses:
//   get_hw_enum():      0x1b803c158 (caches result at 0x1f2feb754, flag at 0x1f2feb758)
//   vp_tunings_global:  0x1f2feb670 (caches result from get_hw_enum, flag at 0x1f2feb674)
#define DSP_GET_HW_ENUM_VA   0x1b803c158ULL
#define DSP_HW_CACHE_VAL_VA  0x1f2feb754ULL
#define DSP_HW_CACHE_FLG_VA  0x1f2feb758ULL
#define DSP_GLOBAL_VAL_VA    0x1f2feb670ULL
#define DSP_GLOBAL_FLG_VA    0x1f2feb674ULL
#define DSP_HW_ENUM_D79      26U

static int g_seeded_dsp = 0;

static int is_disabled(void) {
    char buf[16] = {0};
    int fd = open("/private/var/db/audiofix", O_RDONLY);
    if (fd < 0) return 0;
    ssize_t n = read(fd, buf, sizeof(buf) - 1);
    close(fd);
    if (n <= 0) return 0;
    return strncmp(buf, "off", 3) == 0;
}

static int is_d10_or_d11(void) {
    char hm[32] = {0};
    size_t len = sizeof(hm) - 1;
    if (sysctlbyname("hw.model", hm, &len, NULL, 0) != 0) return 0;
    return strcmp(hm, "D10AP") == 0 || strcmp(hm, "D101AP") == 0 ||
           strcmp(hm, "D11AP") == 0 || strcmp(hm, "D111AP") == 0;
}

static void seed_libaudiodsp(const struct mach_header *mh, intptr_t slide) {
    if (g_seeded_dsp) return;
    Dl_info di;
    if (!dladdr(mh, &di) || !di.dli_fname) return;
    if (!strstr(di.dli_fname, "libAudioDSP.dylib")) return;

    // Verify exact 22H390 prologue of get_hw_enum() before touching writable globals:
    //   adrp x8, 0x1f2feb000; ldrb w9, [x8, #1880]; cmp w9, #1; b.ne +0x10;
    //   adrp x8, 0x1f2feb000; ldr w0, [x8, #1876]; ret
    static const uint32_t expected[7] = {
        0xf01d7d68U, 0x395d6109U, 0x7100053fU, 0x54000081U,
        0xf01d7d68U, 0xb9475500U, 0xd65f03c0U
    };
    const uint32_t *code = (const uint32_t *)(DSP_GET_HW_ENUM_VA + (uint64_t)slide);
    if (memcmp(code, expected, sizeof(expected)) != 0) {
        syslog(LOG_NOTICE, "audiofix: libAudioDSP prologue mismatch (%08x %08x), skipping", code[0], code[1]);
        g_seeded_dsp = 1;
        return;
    }

    uint32_t *cache_val = (uint32_t *)(DSP_HW_CACHE_VAL_VA + (uint64_t)slide);
    uint8_t  *cache_flg = (uint8_t  *)(DSP_HW_CACHE_FLG_VA + (uint64_t)slide);
    uint32_t *glob_val  = (uint32_t *)(DSP_GLOBAL_VAL_VA   + (uint64_t)slide);
    uint8_t  *glob_flg  = (uint8_t  *)(DSP_GLOBAL_FLG_VA   + (uint64_t)slide);

    uint32_t prev_val = *cache_val;
    uint8_t  prev_flg = *cache_flg;
    *cache_val = DSP_HW_ENUM_D79;
    __atomic_store_n(cache_flg, (uint8_t)1, __ATOMIC_RELEASE);

    int patched_glob = 0;
    if (*glob_flg == 1 && *glob_val == 0) {
        *glob_val = DSP_HW_ENUM_D79;
        patched_glob = 1;
    }

    g_seeded_dsp = 1;
    syslog(LOG_NOTICE, "audiofix: seeded libAudioDSP hw_enum=%u (prev=%u/%u glob=%d slide=0x%lx)",
           DSP_HW_ENUM_D79, prev_val, prev_flg, patched_glob, (unsigned long)slide);
}

static void configure_preferences(void) {
    // 1. Add "CarPlay" to com.apple.mediaexperience EndpointManagerDenyList
    CFStringRef mx_domain = CFSTR("com.apple.mediaexperience");
    CFStringRef deny_key  = CFSTR("EndpointManagerDenyList");
    CFStringRef carplay   = CFSTR("CarPlay");

    CFTypeRef existing = CFPreferencesCopyValue(deny_key, mx_domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    int has_carplay = 0;
    CFMutableArrayRef arr = CFArrayCreateMutable(kCFAllocatorDefault, 0, &kCFTypeArrayCallBacks);
    if (existing && CFGetTypeID(existing) == CFArrayGetTypeID()) {
        CFIndex n = CFArrayGetCount((CFArrayRef)existing);
        for (CFIndex i = 0; i < n; i++) {
            CFTypeRef item = CFArrayGetValueAtIndex((CFArrayRef)existing, i);
            CFArrayAppendValue(arr, item);
            if (CFGetTypeID(item) == CFStringGetTypeID() &&
                CFStringCompare((CFStringRef)item, carplay, 0) == kCFCompareEqualTo) {
                has_carplay = 1;
            }
        }
    }
    if (existing) CFRelease(existing);
    if (!has_carplay) {
        CFArrayAppendValue(arr, carplay);
        CFPreferencesSetValue(deny_key, arr, mx_domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(mx_domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        syslog(LOG_NOTICE, "audiofix: added CarPlay to com.apple.mediaexperience EndpointManagerDenyList");
    }
    CFRelease(arr);

    // 2. Force VoiceProcessor_v5 so D10's native VPV5 acoustic tunings are used
    CFStringRef ca_domain = CFSTR("com.apple.coreaudio");
    CFStringRef vp_key    = CFSTR("vp_force_version");
    int32_t v5 = 5;
    CFNumberRef num5 = CFNumberCreate(kCFAllocatorDefault, kCFNumberSInt32Type, &v5);
    CFPreferencesSetAppValue(vp_key, num5, ca_domain);
    CFPreferencesAppSynchronize(ca_domain);
    CFRelease(num5);
    syslog(LOG_NOTICE, "audiofix: set com.apple.coreaudio vp_force_version=5");
}

__attribute__((constructor))
static void audiofix_init(void) {
    if (is_disabled()) {
        syslog(LOG_NOTICE, "audiofix: disabled by /private/var/db/audiofix");
        return;
    }
    if (!is_d10_or_d11()) return;

    configure_preferences();
    _dyld_register_func_for_add_image(seed_libaudiodsp);
}
