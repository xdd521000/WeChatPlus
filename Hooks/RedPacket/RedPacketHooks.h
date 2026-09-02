#import <Foundation/Foundation.h>

@interface RedPacketHooks : NSObject
+ (NSArray *)recentGroups;
+ (NSArray *)allGroups;
+ (NSString *)groupNameForGid:(NSString *)gid;
+ (BOOL)groupEnabledForGid:(NSString *)gid;
+ (void)setGroupEnabled:(BOOL)enabled forGid:(NSString *)gid;

// Install red-packet auto-grab hooks.
+ (void)installHooks;

// Called by the merged CMessageMgr AddMsg:MsgWrap: swizzle in Tweak.m.
+ (void)registerIncoming:(id)wrap;


@end
