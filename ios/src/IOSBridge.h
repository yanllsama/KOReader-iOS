#ifndef KO_IOS_BRIDGE_H
#define KO_IOS_BRIDGE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define KO_IOS_EXPORT __attribute__((visibility("default")))

/* Directory & bundle paths (returned strings are static/autoreleased UTF-8 buffers) */
KO_IOS_EXPORT const char *ko_ios_get_documents_dir(void);
KO_IOS_EXPORT const char *ko_ios_get_data_dir(void);
KO_IOS_EXPORT const char *ko_ios_get_bundle_dir(void);
KO_IOS_EXPORT const char *ko_ios_get_frameworks_dir(void);

/* Device & display info */
KO_IOS_EXPORT const char *ko_ios_get_device_model(void);
KO_IOS_EXPORT const char *ko_ios_get_os_version(void);
KO_IOS_EXPORT double ko_ios_get_screen_scale(void);
KO_IOS_EXPORT int ko_ios_get_screen_dpi(void);
KO_IOS_EXPORT void ko_ios_get_safe_area_insets(int *top, int *bottom, int *left, int *right);

/* Brightness / frontlight (0.0 to 1.0) */
KO_IOS_EXPORT float ko_ios_get_brightness(void);
KO_IOS_EXPORT void ko_ios_set_brightness(float brightness);

/* Power & idle timer */
KO_IOS_EXPORT void ko_ios_set_idle_timer_disabled(int disabled);
KO_IOS_EXPORT int ko_ios_get_battery_level(void); /* 0..100, or -1 if unknown */
KO_IOS_EXPORT int ko_ios_is_charging(void);       /* 1 if charging/full, 0 otherwise */

/* Haptic feedback: 0 = light, 1 = medium, 2 = heavy */
KO_IOS_EXPORT void ko_ios_haptic_feedback(int style);

/* Native iOS integrations */
KO_IOS_EXPORT int ko_ios_open_url(const char *url);
KO_IOS_EXPORT void ko_ios_share_text(const char *text, const char *title);
KO_IOS_EXPORT int ko_ios_lookup_dictionary(const char *word);
KO_IOS_EXPORT void ko_ios_import_file(const char *dest_dir);

/* Logging */
KO_IOS_EXPORT void ko_ios_log(const char *level, const char *message);

#ifdef __cplusplus
}
#endif

#endif /* KO_IOS_BRIDGE_H */
