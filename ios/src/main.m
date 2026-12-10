#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <SDL3/SDL.h>
#import <SDL3/SDL_main.h>

#include <lua.h>
#include <lauxlib.h>
#include <lualib.h>
#include <stdlib.h>
#include <unistd.h>

#include "IOSBridge.h"

/*
 * SDL3 on iOS provides the UIApplicationDelegate and invokes `main(int argc, char *argv[])`
 * on the main thread after UIKit finishes launching.
 */
int main(int argc, char *argv[]) {
    @autoreleasepool {
        const char *bundleDir = ko_ios_get_bundle_dir();
        const char *dataDir = ko_ios_get_data_dir();
        const char *docsDir = ko_ios_get_documents_dir();
        const char *frameworksDir = ko_ios_get_frameworks_dir();

        ko_ios_log("INFO", "Booting KOReader for iOS...");
        NSLog(@"[KOReader-iOS] bundleDir=%s", bundleDir);
        NSLog(@"[KOReader-iOS] dataDir=%s", dataDir);
        NSLog(@"[KOReader-iOS] frameworksDir=%s", frameworksDir);

        /* Configure KOReader environment variables */
        setenv("IS_IOS", "1", 1);
        setenv("KO_HOME", dataDir, 1);
        setenv("KO_IOS_BUNDLE_DIR", bundleDir, 1);
        setenv("KO_IOS_DOCS_DIR", docsDir, 1);
        setenv("KO_IOS_FRAMEWORKS_DIR", frameworksDir, 1);
        /* Avoid `io.popen("brew --prefix")` in ffi/loadlib.lua on iOS */
        setenv("KO_DYLD_PREFIX", frameworksDir, 1);
        /* Force SDL3 fullscreen native Retina resolution */
        setenv("SDL_FULLSCREEN", "1", 1);

        /* Set FONTDIR so MuPDF and crengine find bundled fonts */
        NSString *fontDir = [[NSString stringWithUTF8String:bundleDir]
            stringByAppendingPathComponent:@"fonts"];
        setenv("FONTDIR", fontDir.UTF8String, 1);

        /* Ensure working directory is koreader-bundle so relative requires work */
        if (chdir(bundleDir) != 0) {
            NSLog(@"[KOReader-iOS] ERROR: chdir(%s) failed!", bundleDir);
            return 1;
        }

        /* Initialize LuaJIT state (compiled with -DLUAJIT_DISABLE_JIT for iOS W^X compliance) */
        lua_State *L = luaL_newstate();
        if (!L) {
            ko_ios_log("ERROR", "Failed to create LuaJIT state");
            return 1;
        }
        luaL_openlibs(L);

        /* Pass any launch arguments (e.g., opened document path) into global `arg` */
        lua_newtable(L);
        for (int i = 0; i < argc; i++) {
            lua_pushstring(L, argv[i]);
            lua_rawseti(L, -2, i);
        }
        lua_setglobal(L, "arg");

        /* Run iOS entry script */
        NSString *entryScript = [[NSString stringWithUTF8String:bundleDir]
            stringByAppendingPathComponent:@"llapp_main_ios.lua"];

        int status = luaL_dofile(L, entryScript.UTF8String);
        if (status != 0) {
            const char *err = lua_tostring(L, -1);
            NSLog(@"[KOReader-iOS] FATAL Lua error: %s", err ? err : "(unknown)");
            lua_pop(L, 1);
        }

        lua_close(L);
        return status;
    }
}
