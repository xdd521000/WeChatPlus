#import <Foundation/Foundation.h>

// Adapter layer: registers WeChatPlus into the third-party wcplugins organizer
// using its public registration interface.
@interface WCPluginsAdapter : NSObject
+ (void)registerToWCPlugins;
@end
