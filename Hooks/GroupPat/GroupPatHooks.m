#import "GroupPatHooks.h"
#import "Core/WeChatConfig.h"
#import <objc/runtime.h>
#import <objc/message.h>

static id g_patMgr = nil;
static id g_contactMgr = nil;

static void logPat(NSString *msg) {
    NSString *path = [[NSHomeDirectory() stringByAppendingPathComponent:@"Documents/wechatplus_log.txt"] copy];
    NSString *line = [NSString stringWithFormat:@"[%lld] %@\n", (long long)[[NSDate date] timeIntervalSince1970], msg];
    NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:path];
    if (!fh) {
        [line writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
    } else {
        [fh seekToEndOfFile];
        [fh writeData:[line dataUsingEncoding:NSUTF8StringEncoding]];
        [fh closeFile];
    }
}

@implementation GroupPatHooks

+ (void)setPatMgr:(id)mgr { g_patMgr = mgr; logPat([NSString stringWithFormat:@"setPatMgr: %@", mgr]); }
+ (void)setContactMgr:(id)mgr { g_contactMgr = mgr; logPat([NSString stringWithFormat:@"setContactMgr: %@", mgr]); }

#pragma mark - Members

+ (NSString *)usernameOfMember:(id)member {
    if (!member) return nil;
    if ([member isKindOfClass:[NSString class]]) {
        return member;
    }
    @try {
        id v = [member valueForKey:@"m_nsUsrName"];
        if ([v isKindOfClass:[NSString class]]) {
            return v;
        }
    } @catch (NSException *e) {
        // ignore
    }
    return nil;
}

+ (NSArray<NSString *> *)memberUsernamesOfRoom:(NSString *)roomID {
    if (!g_contactMgr || roomID.length == 0) {
        return nil;
    }
    // Member wxids are the keys of the group contact's ChatRoomData.m_dicData.
    // Must run on the main thread (WeChat objects are main-thread bound).
    id group = nil;
    @try {
        group = [g_contactMgr performSelector:NSSelectorFromString(@"getContactByName:")
                                   withObject:roomID];
    } @catch (NSException *e) {
        logPat([NSString stringWithFormat:@"memberUsernames: getContactByName EXC %@", e.reason]);
    }
    if (!group) {
        return nil;
    }
    id crd = nil;
    @try { crd = [group valueForKey:@"m_ChatRoomData"]; } @catch (NSException *e) {}
    id dic = nil;
    @try { dic = [crd valueForKey:@"m_dicData"]; } @catch (NSException *e) {}
    if ([dic isKindOfClass:[NSDictionary class]]) {
        NSArray *keys = [dic allKeys];
        logPat([NSString stringWithFormat:@"memberUsernames: room=%@ count=%lu", roomID, (unsigned long)keys.count]);
        return keys;
    }
    return nil;
}

+ (NSString *)selfUsername {
    if (!g_contactMgr) {
        return nil;
    }
    id selfContact = [g_contactMgr performSelector:NSSelectorFromString(@"getSelfContact")];
    return [self usernameOfMember:selfContact];
}

#pragma mark - Send pat

+ (BOOL)sendPatToUsername:(NSString *)username inRoom:(NSString *)roomID fromUser:(NSString *)fromUser scene:(unsigned long long)scene {
    if (!g_patMgr || username.length == 0 || roomID.length == 0) {
        logPat([NSString stringWithFormat:@"sendPat fail (no mgr/user/room) u=%@ r=%@", username, roomID]);
        return NO;
    }
    // Build a SendPatWrap exactly like WeChat does (verified live): fromUserName
    // (self) is required, key is auto-generated. Group chat: scene = 2, chat = room id.
    // Private chat: scene = 1, chat = the friend's wxid (same as pattedUserName).
    Class wrapCls = NSClassFromString(@"SendPatWrap");
    if (!wrapCls) {
        logPat(@"sendPat fail: no SendPatWrap class");
        return NO;
    }
    id wrap = [[wrapCls alloc] init];
    if (!wrap) {
        return NO;
    }
    if (fromUser.length > 0) {
        ((void (*)(id, SEL, id))objc_msgSend)(wrap, NSSelectorFromString(@"setFromUserName:"), fromUser);
    }
    ((void (*)(id, SEL, id))objc_msgSend)(wrap, NSSelectorFromString(@"setPattedUserName:"), username);
    ((void (*)(id, SEL, id))objc_msgSend)(wrap, NSSelectorFromString(@"setChatUserName:"), roomID);
    ((void (*)(id, SEL, unsigned long long))objc_msgSend)(wrap, NSSelectorFromString(@"setScene:"), scene);
    ((void (*)(id, SEL, unsigned long long))objc_msgSend)(wrap, NSSelectorFromString(@"setStatus:"), (unsigned long long)0);

    SEL sel = NSSelectorFromString(@"sendPat:");
    if (![g_patMgr respondsToSelector:sel]) {
        logPat(@"sendPat fail: no sendPat: selector");
        return NO;
    }
    BOOL ok = ((BOOL (*)(id, SEL, id))objc_msgSend)(g_patMgr, sel, wrap);
    logPat([NSString stringWithFormat:@"sendPat u=%@ r=%@ from=%@ scene=%llu ok=%d", username, roomID, fromUser, scene, ok]);
    return ok;
}

+ (BOOL)sendPatToUsername:(NSString *)username inRoom:(NSString *)roomID fromUser:(NSString *)fromUser {
    return [self sendPatToUsername:username inRoom:roomID fromUser:fromUser scene:2];
}

+ (void)patFriend:(NSString *)peerID times:(NSInteger)times {
    logPat([NSString stringWithFormat:@"patFriend: peer=%@ times=%ld", peerID, (long)times]);
    if (!g_patMgr || peerID.length == 0 || times <= 0) {
        return;
    }
    NSString *selfName = [self selfUsername];
    logPat([NSString stringWithFormat:@"patFriend: self=%@", selfName]);
    NSString *peer = [peerID copy];
    NSString *from = [selfName copy];
    // Safety cap so a misconfiguration cannot spam forever.
    NSInteger total = MIN(times, 300);
    double interval = [WeChatConfig doubleForKey:@"patC2CInterval" defaultValue:0.2];
    for (NSInteger i = 0; i < total; i++) {
        int64_t delay = (int64_t)((i + 1) * interval * NSEC_PER_SEC);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, delay),
                       dispatch_get_main_queue(), ^{
            [self sendPatToUsername:peer inRoom:peer fromUser:from scene:1];
        });
    }
    logPat([NSString stringWithFormat:@"patFriend: scheduled=%ld interval=%.2f", (long)total, interval]);
}

+ (void)patAllInRoom:(NSString *)roomID {
    logPat([NSString stringWithFormat:@"patAllInRoom: %@", roomID]);
    if (!g_patMgr || roomID.length == 0) {
        return;
    }
    NSArray<NSString *> *members = [self memberUsernamesOfRoom:roomID];
    if (members.count == 0) {
        logPat(@"patAllInRoom: no members");
        return;
    }
    NSString *selfName = [self selfUsername];
    logPat([NSString stringWithFormat:@"patAllInRoom: self=%@ members=%lu", selfName, (unsigned long)members.count]);
    NSArray<NSString *> *copy = [members copy];
    NSString *room = [roomID copy];
    NSString *from = [selfName copy];
    NSInteger maxCount = [WeChatConfig integerForKey:@"patMaxCount" defaultValue:30];
    NSInteger total = maxCount > 0 ? MIN((NSInteger)copy.count, maxCount) : (NSInteger)copy.count;
    NSInteger sent = 0;
    for (NSInteger i = 0; i < total; i++) {
        NSString *u = copy[i];
        if (from.length > 0 && [u isEqualToString:from]) {
            continue;
        }
        sent++;
        double interval = [WeChatConfig doubleForKey:@"patInterval" defaultValue:0.5];
        int64_t delay = (int64_t)(sent * interval * NSEC_PER_SEC);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, delay),
                       dispatch_get_main_queue(), ^{
            [self sendPatToUsername:u inRoom:room fromUser:from scene:2];
        });
    }
    logPat([NSString stringWithFormat:@"patAllInRoom: scheduled=%ld (interval %.2f)", (long)sent, [WeChatConfig doubleForKey:@"patInterval" defaultValue:0.5]]);
}

@end