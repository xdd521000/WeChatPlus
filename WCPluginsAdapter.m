#import "WCPluginsAdapter.h"
#import <objc/message.h>

// wcplugins plugin model (verified via runtime probe):
//   WCPluginModel: key/title/version/controller(NSString class name)/isController
//   WCPluginsMgr.plugins : NSMutableArray<WCPluginModel>
// Register by building a WCPluginModel directly and appending it.
@implementation WCPluginsAdapter

+ (void)registerToWCPlugins {
    @try {
        if (![NSThread isMainThread]) {
            dispatch_async(dispatch_get_main_queue(), ^{ [self registerToWCPlugins]; });
            return;
        }
        Class mgr = NSClassFromString(@"WCPluginsMgr");
        if (!mgr) return;
        if (![mgr respondsToSelector:NSSelectorFromString(@"sharedInstance")]) return;
        id m = ((id (*)(id, SEL))objc_msgSend)((id)mgr, NSSelectorFromString(@"sharedInstance"));
        if (!m) return;
        NSMutableArray *plugins = [m valueForKey:@"plugins"];
        if (![plugins isKindOfClass:[NSMutableArray class]]) return;

        NSString *const myTitle = @"小叮当拍一拍全部";

        // Remove any stale entries for this plugin (duplicates / corrupt ones).
        NSMutableArray *toRemove = [NSMutableArray array];
        BOOL healthy = NO;
        for (id p in [NSArray arrayWithArray:plugins]) {
            id t = nil; @try { t = [p valueForKey:@"title"]; } @catch (NSException *e) {}
            if ([t isEqualToString:myTitle]) {
                // only keep a healthy entry (has controller class name)
                id c = nil; @try { c = [p valueForKey:@"controller"]; } @catch (NSException *e) {}
                if (!healthy && [c isKindOfClass:[NSString class]] && [c length] > 0) {
                    healthy = YES; // keep this one
                } else {
                    [toRemove addObject:p];
                }
            }
        }
        if ([toRemove count] > 0) {
            [plugins removeObjectsInArray:toRemove];
        }
        if (healthy) return; // already registered cleanly

        // Build a fresh WCPluginModel.
        Class modelCls = NSClassFromString(@"WCPluginModel");
        if (!modelCls) return;
        id model = [[modelCls alloc] init];
        if (!model) return;
        [model setValue:myTitle forKey:@"title"];
        [model setValue:@"0.2.0" forKey:@"version"];
        // controller must be the class NAME string (same as other plugins).
        [model setValue:@"WeChatPlusSettingsViewController" forKey:@"controller"];
        [model setValue:@YES forKey:@"isController"];
        [plugins addObject:model];
    } @catch (NSException *e) {
        // never crash WeChat on registration failure
    }
}

@end
