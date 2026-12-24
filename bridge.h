#import <AppKit/AppKit.h>
#import <dlfcn.h>

// MenuBarClientCore is private: it is the only thing on macOS 27 that hides other apps' menu bar items.
// Technique from https://github.com/happy666End/MenuBarHider (MIT).
@interface NSObject (MenuBarClientCore)
- (instancetype)initWithAllowedSystemItems:(NSArray *)items allowedBundleIdentifiers:(NSArray *)apps;
- (void)activateWithConfiguration:(id)configuration completionHandler:(void (^)(NSError *_Nullable))done;
- (void)invalidate;
@end

/// Shows only these apps' items until the result is invalidated or this process ends. nil if macOS no longer offers it.
static inline NSObject *_Nullable ShowOnly(NSArray<NSString *> *_Nonnull apps, void (^_Nonnull done)(NSError *_Nullable)) {
    dlopen("/System/Library/PrivateFrameworks/MenuBarClientCore.framework/MenuBarClientCore", RTLD_NOW);
    Class assertion = NSClassFromString(@"MBAssessmentModeAssertion");
    Class configuration = NSClassFromString(@"MBAssessmentModeConfiguration");
    if (![assertion instancesRespondToSelector:@selector(activateWithConfiguration:completionHandler:)] ||
        ![assertion instancesRespondToSelector:@selector(invalidate)] ||
        ![configuration instancesRespondToSelector:@selector(initWithAllowedSystemItems:allowedBundleIdentifiers:)]) return nil;
    NSMutableArray *systemItems = [NSMutableArray array];  // every system item: battery, Wi-Fi, clock...
    for (int i = 0; i < 256; i++) [systemItems addObject:@(i)];
    NSObject *active = [assertion new];
    [active activateWithConfiguration:[[configuration alloc] initWithAllowedSystemItems:systemItems allowedBundleIdentifiers:apps]
                    completionHandler:done];
    return active;
}
