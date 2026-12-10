#import "IOSBridge.h"
#import <UIKit/UIKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <sys/utsname.h>

static void run_on_main_sync(dispatch_block_t block) {
    if ([NSThread isMainThread]) {
        block();
    } else {
        dispatch_sync(dispatch_get_main_queue(), block);
    }
}

static void run_on_main_async(dispatch_block_t block) {
    if ([NSThread isMainThread]) {
        block();
    } else {
        dispatch_async(dispatch_get_main_queue(), block);
    }
}

static UIWindow *ko_key_window(void) {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (scene.activationState == UISceneActivationStateForegroundActive &&
            [scene isKindOfClass:[UIWindowScene class]]) {
            UIWindowScene *ws = (UIWindowScene *)scene;
            for (UIWindow *w in ws.windows) {
                if (w.isKeyWindow) {
                    return w;
                }
            }
            if (ws.windows.firstObject) {
                return ws.windows.firstObject;
            }
        }
    }
    return nil;
}

static UIViewController *ko_top_view_controller(void) {
    UIWindow *window = ko_key_window();
    UIViewController *vc = window.rootViewController;
    while (vc.presentedViewController) {
        vc = vc.presentedViewController;
    }
    return vc;
}

/* ---------------- Document Picker Delegate ---------------- */

@interface KODocumentPickerDelegate : NSObject <UIDocumentPickerDelegate>
@property (nonatomic, copy) NSString *destinationDir;
@end

@implementation KODocumentPickerDelegate

- (void)documentPicker:(UIDocumentPickerViewController *)controller
didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *destRoot = self.destinationDir.length > 0
        ? self.destinationDir
        : [NSString stringWithUTF8String:ko_ios_get_documents_dir()];

    for (NSURL *url in urls) {
        BOOL accessing = [url startAccessingSecurityScopedResource];
        NSString *filename = url.lastPathComponent;
        NSString *destPath = [destRoot stringByAppendingPathComponent:filename];
        NSURL *destURL = [NSURL fileURLWithPath:destPath];

        NSError *error = nil;
        if ([fm fileExistsAtPath:destPath]) {
            [fm removeItemAtURL:destURL error:nil];
        }
        [fm copyItemAtURL:url toURL:destURL error:&error];
        if (error) {
            NSLog(@"[KOReader-iOS] Failed to import %@: %@", filename, error.localizedDescription);
        } else {
            NSLog(@"[KOReader-iOS] Imported book to %@", destPath);
        }

        if (accessing) {
            [url stopAccessingSecurityScopedResource];
        }
    }
}

@end

static KODocumentPickerDelegate *g_picker_delegate = nil;

/* ---------------- Paths ---------------- */

static char g_docs_dir[1024];
static char g_data_dir[1024];
static char g_bundle_dir[1024];
static char g_frameworks_dir[1024];
static char g_device_model[128];
static char g_os_version[64];

const char *ko_ios_get_documents_dir(void) {
    if (g_docs_dir[0] == '\0') {
        NSArray<NSString *> *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
        NSString *dir = paths.firstObject ?: NSTemporaryDirectory();
        strlcpy(g_docs_dir, dir.UTF8String, sizeof(g_docs_dir));
    }
    return g_docs_dir;
}

const char *ko_ios_get_data_dir(void) {
    if (g_data_dir[0] == '\0') {
        NSString *docs = [NSString stringWithUTF8String:ko_ios_get_documents_dir()];
        NSString *data = [docs stringByAppendingPathComponent:@"koreader"];
        [[NSFileManager defaultManager] createDirectoryAtPath:data
                                  withIntermediateDirectories:YES
                                                   attributes:nil
                                                        error:nil];
        strlcpy(g_data_dir, data.UTF8String, sizeof(g_data_dir));
    }
    return g_data_dir;
}

const char *ko_ios_get_bundle_dir(void) {
    if (g_bundle_dir[0] == '\0') {
        NSString *bundlePath = [[NSBundle mainBundle].resourcePath
            stringByAppendingPathComponent:@"koreader-bundle"];
        strlcpy(g_bundle_dir, bundlePath.UTF8String, sizeof(g_bundle_dir));
    }
    return g_bundle_dir;
}

const char *ko_ios_get_frameworks_dir(void) {
    if (g_frameworks_dir[0] == '\0') {
        NSString *fwPath = [NSBundle mainBundle].privateFrameworksPath;
        if (!fwPath) {
            fwPath = [[NSBundle mainBundle].bundlePath stringByAppendingPathComponent:@"Frameworks"];
        }
        strlcpy(g_frameworks_dir, fwPath.UTF8String, sizeof(g_frameworks_dir));
    }
    return g_frameworks_dir;
}

/* ---------------- Device & Display Info ---------------- */

const char *ko_ios_get_device_model(void) {
    if (g_device_model[0] == '\0') {
        struct utsname systemInfo;
        uname(&systemInfo);
        strlcpy(g_device_model, systemInfo.machine, sizeof(g_device_model));
    }
    return g_device_model;
}

const char *ko_ios_get_os_version(void) {
    if (g_os_version[0] == '\0') {
        run_on_main_sync(^{
            NSString *ver = UIDevice.currentDevice.systemVersion ?: @"15.0";
            strlcpy(g_os_version, ver.UTF8String, sizeof(g_os_version));
        });
    }
    return g_os_version;
}

double ko_ios_get_screen_scale(void) {
    __block double scale = 2.0;
    run_on_main_sync(^{
        scale = UIScreen.mainScreen.nativeScale;
    });
    return scale;
}

int ko_ios_get_screen_dpi(void) {
    __block int dpi = 326;
    run_on_main_sync(^{
        CGFloat scale = UIScreen.mainScreen.nativeScale;
        if (UIDevice.currentDevice.userInterfaceIdiom == UIUserInterfaceIdiomPad) {
            dpi = (scale >= 2.0) ? 264 : 132;
        } else {
            dpi = (scale >= 3.0) ? 460 : 326;
        }
    });
    return dpi;
}

void ko_ios_get_safe_area_insets(int *top, int *bottom, int *left, int *right) {
    __block int t = 0, b = 0, l = 0, r = 0;
    run_on_main_sync(^{
        UIWindow *win = ko_key_window();
        if (win) {
            UIEdgeInsets insets = win.safeAreaInsets;
            CGFloat scale = UIScreen.mainScreen.nativeScale;
            t = (int)lrint(insets.top * scale);
            b = (int)lrint(insets.bottom * scale);
            l = (int)lrint(insets.left * scale);
            r = (int)lrint(insets.right * scale);
        }
    });
    if (top) *top = t;
    if (bottom) *bottom = b;
    if (left) *left = l;
    if (right) *right = r;
}

/* ---------------- Brightness & Power ---------------- */

float ko_ios_get_brightness(void) {
    __block float level = 0.5f;
    run_on_main_sync(^{
        level = (float)UIScreen.mainScreen.brightness;
    });
    return level;
}

void ko_ios_set_brightness(float brightness) {
    float clamped = brightness < 0.0f ? 0.0f : (brightness > 1.0f ? 1.0f : brightness);
    run_on_main_async(^{
        UIScreen.mainScreen.brightness = clamped;
    });
}

void ko_ios_set_idle_timer_disabled(int disabled) {
    run_on_main_async(^{
        UIApplication.sharedApplication.idleTimerDisabled = (disabled != 0);
    });
}

int ko_ios_get_battery_level(void) {
    __block int pct = -1;
    run_on_main_sync(^{
        UIDevice *dev = UIDevice.currentDevice;
        if (!dev.isBatteryMonitoringEnabled) {
            dev.batteryMonitoringEnabled = YES;
        }
        float level = dev.batteryLevel;
        if (level >= 0.0f) {
            pct = (int)lrintf(level * 100.0f);
        }
    });
    return pct;
}

int ko_ios_is_charging(void) {
    __block int charging = 0;
    run_on_main_sync(^{
        UIDevice *dev = UIDevice.currentDevice;
        if (!dev.isBatteryMonitoringEnabled) {
            dev.batteryMonitoringEnabled = YES;
        }
        UIDeviceBatteryState state = dev.batteryState;
        charging = (state == UIDeviceBatteryStateCharging || state == UIDeviceBatteryStateFull) ? 1 : 0;
    });
    return charging;
}

/* ---------------- Haptics & Native UI ---------------- */

void ko_ios_haptic_feedback(int style) {
    run_on_main_async(^{
        UIImpactFeedbackStyle impactStyle = UIImpactFeedbackStyleLight;
        if (style == 1) {
            impactStyle = UIImpactFeedbackStyleMedium;
        } else if (style >= 2) {
            impactStyle = UIImpactFeedbackStyleHeavy;
        }
        UIImpactFeedbackGenerator *gen = [[UIImpactFeedbackGenerator alloc] initWithStyle:impactStyle];
        [gen prepare];
        [gen impactOccurred];
    });
}

int ko_ios_open_url(const char *url) {
    if (!url || url[0] == '\0') return 0;
    NSString *urlStr = [NSString stringWithUTF8String:url];
    NSURL *nsUrl = [NSURL URLWithString:urlStr];
    if (!nsUrl) return 0;
    run_on_main_async(^{
        [UIApplication.sharedApplication openURL:nsUrl options:@{} completionHandler:nil];
    });
    return 1;
}

void ko_ios_share_text(const char *text, const char *title) {
    if (!text) return;
    NSString *nsText = [NSString stringWithUTF8String:text];
    NSString *nsTitle = title ? [NSString stringWithUTF8String:title] : nil;
    run_on_main_async(^{
        UIViewController *vc = ko_top_view_controller();
        if (!vc) return;
        NSArray *items = nsTitle.length > 0 ? @[nsTitle, nsText] : @[nsText];
        UIActivityViewController *activity = [[UIActivityViewController alloc] initWithActivityItems:items
                                                                               applicationActivities:nil];
        activity.popoverPresentationController.sourceView = vc.view;
        activity.popoverPresentationController.sourceRect = CGRectMake(
            CGRectGetMidX(vc.view.bounds), CGRectGetMidY(vc.view.bounds), 1, 1);
        [vc presentViewController:activity animated:YES completion:nil];
    });
}

int ko_ios_lookup_dictionary(const char *word) {
    if (!word || word[0] == '\0') return 0;
    NSString *term = [NSString stringWithUTF8String:word];
    if (![UIReferenceLibraryViewController dictionaryHasDefinitionForTerm:term]) {
        return 0;
    }
    run_on_main_async(^{
        UIViewController *vc = ko_top_view_controller();
        if (!vc) return;
        UIReferenceLibraryViewController *dictVC = [[UIReferenceLibraryViewController alloc] initWithTerm:term];
        [vc presentViewController:dictVC animated:YES completion:nil];
    });
    return 1;
}

void ko_ios_import_file(const char *dest_dir) {
    NSString *dest = dest_dir ? [NSString stringWithUTF8String:dest_dir] : nil;
    run_on_main_async(^{
        UIViewController *vc = ko_top_view_controller();
        if (!vc) return;
        if (!g_picker_delegate) {
            g_picker_delegate = [[KODocumentPickerDelegate alloc] init];
        }
        g_picker_delegate.destinationDir = dest;

        NSArray<UTType *> *types = @[UTTypeItem];
        UIDocumentPickerViewController *picker =
            [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:types asCopy:NO];
        picker.allowsMultipleSelection = YES;
        picker.delegate = g_picker_delegate;
        [vc presentViewController:picker animated:YES completion:nil];
    });
}

void ko_ios_log(const char *level, const char *message) {
    NSLog(@"[KOReader/%s] %s", level ? level : "INFO", message ? message : "");
}
