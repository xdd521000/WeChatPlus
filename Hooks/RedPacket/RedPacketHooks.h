#import <Foundation/Foundation.h>

@interface RedPacketHooks : NSObject

// Install red-packet auto-grab hooks.
+ (void)installHooks;

// Called by the merged CMessageMgr AddMsg:MsgWrap: swizzle in Tweak.m.
+ (void)registerIncoming:(id)wrap;

// Runtime status: whether the red-packet module was found on this WeChat build.
+ (BOOL)moduleReady;

@end
