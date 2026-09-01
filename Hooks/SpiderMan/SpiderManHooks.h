#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

@interface SpiderManHooks : NSObject

// Install all MJ spider-man easter egg hooks + state + lifecycle observers.
+ (void)installHooks;

// Called by the merged CMessageMgr AddMsg:MsgWrap: swizzle in Tweak.m.
+ (void)registerIncoming:(id)wrap;

// Asset helpers used by the settings subpage.
+ (BOOL)assetsReady;
+ (void)ensureAssets;
+ (void)deleteAssets;

@end
