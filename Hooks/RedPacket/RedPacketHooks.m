#import "RedPacketHooks.h"
#import "Core/WeChatConfig.h"
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

static BOOL RPHooksInstalled;

static void RPLogUnused(NSString *fmt, ...) {
    @try {
        va_list ap; va_start(ap, fmt);
        NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:ap];
        va_end(ap);
        NSString *path = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/redpacket_diag.txt"];
        NSString *old = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];
        NSString *merged = old.length ? [old stringByAppendingString:msg] : msg;
        [merged writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
    } @catch (NSException *e) {}
}



static id RPContactMgr;

static void (*origContactInit)(id, SEL);
static void newContactInit(id self, SEL _cmd) {
    RPContactMgr = self;
    if (origContactInit) origContactInit(self, _cmd);
}

static NSString *RPSelfWxid(void) {
    @try {
        if (!RPContactMgr) return nil;
        id contact = [RPContactMgr performSelector:NSSelectorFromString(@"getSelfContact")];
        return [contact valueForKey:@"m_nsUsr"];
    } @catch (NSException *e) { return nil; }
}

static BOOL RPIsOwnRedPacket(id wrap) {
    NSString *from = nil;
    @try { from = [wrap valueForKey:@"m_nsFromUsr"]; } @catch (NSException *e) {}
    NSString *selfWxid = RPSelfWxid();
    return from.length && selfWxid.length && [from isEqualToString:selfWxid];
}


static id RPSavedMgr;
static id RPSavedChatVC;
static char RPCurrentGidKey;

static BOOL swizzleInstance(Class cls, SEL sel, IMP newImp, IMP *origOut) {
    if (!cls || !sel || !newImp || !origOut) return NO;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return NO;
    *origOut = method_getImplementation(m);
    method_setImplementation(m, newImp);
    return YES;
}

static BOOL RPEnabled(void) {
    return [WeChatConfig boolForKey:@"redEnabled" defaultValue:NO];
}

static BOOL RPAutoOpen(void) {
    return [WeChatConfig boolForKey:@"redAutoOpen" defaultValue:YES];
}

static double RPDelay(void) {
    double d = [WeChatConfig doubleForKey:@"redDelay" defaultValue:1.0];
    if (d < 0.1) d = 1.0;
    if (d > 10.0) d = 10.0;
    return d;
}

static BOOL RPIsRedPacket(id wrap) {
    NSInteger type = [[wrap valueForKey:@"m_uiMessageType"] integerValue];
    if (type != 49) return NO;
    NSString *content = nil;
    @try { content = [wrap valueForKey:@"m_nsContent"]; } @catch (NSException *e) {}
    if (content.length == 0) return NO;
    if ([content containsString:@"wxpay"] || [content containsString:@"wcpay"] ||
        [content containsString:@"hongbao"] || [content containsString:@"红包"]) {
        return YES;
    }
    return NO;
}

// Group whitelist mode: only grab when this group's switch in group chat info page is ON.
static BOOL RPAllowedGroup(id wrap) {
    BOOL mode = [WeChatConfig boolForKey:@"redGroupMode" defaultValue:NO];
    if (!mode) return YES;
    NSString *toUsr = nil;
    @try { toUsr = [wrap valueForKey:@"m_nsToUsr"]; } @catch (NSException *e) {}
    if (![toUsr hasSuffix:@"@chatroom"]) return YES;
    NSString *key = [@"redGroupEnabled_" stringByAppendingString:toUsr];
    return [WeChatConfig boolForKey:key defaultValue:NO];
}

static UIViewController *RPCurrentChatVC(void) {
    NSMutableArray<UIWindow *> *windows = [NSMutableArray array];
    for (UIWindowScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        [windows addObjectsFromArray:scene.windows];
    }
    if (windows.count == 0) [windows addObjectsFromArray:UIApplication.sharedApplication.windows];
    Class chatCls = NSClassFromString(@"BaseMsgContentViewController");
    __block UIViewController *found = nil;
    __block void (^search)(UIViewController *);
    search = ^(UIViewController *vc) {
        if (!vc || found) return;
        if (chatCls && [vc isKindOfClass:chatCls]) { found = vc; return; }
        if ([vc isKindOfClass:UINavigationController.class]) {
            for (UIViewController *c in ((UINavigationController *)vc).viewControllers) search(c);
            return;
        }
        if ([vc isKindOfClass:UITabBarController.class]) {
            for (UIViewController *c in ((UITabBarController *)vc).viewControllers) search(c);
            return;
        }
        if (vc.presentedViewController) search(vc.presentedViewController);
        for (UIViewController *child in vc.childViewControllers) search(child);
    };
    for (UIWindow *window in windows) {
        if (!window || window.hidden || window.alpha <= 0.0) continue;
        search(window.rootViewController);
        if (found) break;
    }
    return found;
}

// Tap the real "開" button (action targets OnOpenRedEnvelopes).
static void RPTapOpenButtonInView(UIView *view, BOOL *done) {
    if (!view || *done) return;
    if ([view isKindOfClass:UIButton.class]) {
        UIButton *btn = (UIButton *)view;
        BOOL isOpen = NO;
        for (id target in btn.allTargets) {
            for (NSString *action in [btn actionsForTarget:target forControlEvent:UIControlEventTouchUpInside]) {
                if ([action containsString:@"OpenRedEnvelopes"]) { isOpen = YES; break; }
            }
            if (isOpen) break;
        }
        if (isOpen) {
            *done = YES;
            [btn sendActionsForControlEvents:UIControlEventTouchUpInside];
            return;
        }
    }
    for (UIView *sub in view.subviews) RPTapOpenButtonInView(sub, done);
}

static void RPTapOpenButton(void) {
    NSMutableArray<UIWindow *> *windows = [NSMutableArray array];
    for (UIWindowScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        [windows addObjectsFromArray:scene.windows];
    }
    if (windows.count == 0) [windows addObjectsFromArray:UIApplication.sharedApplication.windows];
    BOOL done = NO;
    for (UIWindow *window in windows) {
        if (!window || window.hidden) continue;
        RPTapOpenButtonInView(window, &done);
        if (done) return;
    }
}

// Auto-grab: wait redDelay seconds, open receive page then tap 開.
static void RPTryOpen(id wrap) {
    if (!RPEnabled() || !RPAutoOpen() || !RPIsRedPacket(wrap)) return;
    if (!RPAllowedGroup(wrap)) return;
    // Skip own red packets unless enabled.
    BOOL grabOwn = [WeChatConfig boolForKey:@"redGrabOwn" defaultValue:NO];
    if (!grabOwn && RPIsOwnRedPacket(wrap)) return;
    double delay = RPDelay();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        @try {
            id mgr = RPSavedMgr;
            UIViewController *chatVC = RPSavedChatVC ?: RPCurrentChatVC();
            if (!mgr || !chatVC) return;
            id data = [[NSClassFromString(@"WCRedEnvelopesControlData") alloc] init];
            if (!data) return;
            [data setValue:wrap forKey:@"m_oSelectedMessageWrap"];
            // Group red packet vs private (C2C) red packet use different receive methods.
            NSString *toUsr = nil;
            @try { toUsr = [wrap valueForKey:@"m_nsToUsr"]; } @catch (NSException *e) {}
            BOOL isGroup = [toUsr hasSuffix:@"@chatroom"];
            NSString *selName = isGroup ? @"startReceiveRedEnvelopesLogic:Data:" : @"startReceiveRedEnvelopesLogicByC2C:Data:";
            SEL sel = NSSelectorFromString(selName);
            if (![mgr respondsToSelector:sel]) return;
            ((void (*)(id, SEL, id, id))objc_msgSend)(mgr, sel, chatVC, data);
            double attempts[] = {0.2, 0.4, 0.7, 1.2};
            for (int rp = 0; rp < 4; rp++) {
                double rdelay = attempts[rp];
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(rdelay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    RPTapOpenButton();
                });
            }
        } @catch (NSException *e) {}
    });
}

static void RPRegisterIncoming(id wrap) {
    if (!RPEnabled() || !RPIsRedPacket(wrap)) return;
    RPTryOpen(wrap);
}

// ---- CMessageMgr incoming hooks ----
static void (*origSyncAdd)(id, SEL, id);
static void newSyncAdd(id self, SEL _cmd, id wrap) {
    RPRegisterIncoming(wrap);
    if (origSyncAdd) origSyncAdd(self, _cmd, wrap);
}

static void (*origAsyncAdd)(id, SEL, id, id);
static void newAsyncAdd(id self, SEL _cmd, id first, id second) {
    RPRegisterIncoming(second ?: first);
    if (origAsyncAdd) origAsyncAdd(self, _cmd, first, second);
}

static void (*origAsyncAddSession)(id, SEL, id, id);
static void newAsyncAddSession(id self, SEL _cmd, id session, id wrap) {
    RPRegisterIncoming(wrap ?: session);
    if (origAsyncAddSession) origAsyncAddSession(self, _cmd, session, wrap);
}

// ---- Capture WCRedEnvelopesControlMgr instance (needs one manual open first) ----
static void (*origRecv2)(id, SEL, id, id);
static void newRecv2(id self, SEL _cmd, id a1, id a2) {
    RPSavedMgr = self;
    if (a1) RPSavedChatVC = a1;
    if (origRecv2) origRecv2(self, _cmd, a1, a2);
}

static void (*origRecv3)(id, SEL, id, id, id);
static void newRecv3(id self, SEL _cmd, id a1, id a2, id a3) {
    RPSavedMgr = self;
    if (a1) RPSavedChatVC = a1;
    if (origRecv3) origRecv3(self, _cmd, a1, a2, a3);
}

static void (*origRecvC2C)(id, SEL, id, id);
static void newRecvC2C(id self, SEL _cmd, id a1, id a2) {
    RPSavedMgr = self;
    if (a1) RPSavedChatVC = a1;
    if (origRecvC2C) origRecvC2C(self, _cmd, a1, a2);
}

// ---- Group chat info page hook (switch injection placeholder - reserved) ----
static void (*origRoomInfoAppear)(id, SEL, BOOL);


static void newRoomInfoAppear(id self, SEL _cmd, BOOL animated) {
    if (origRoomInfoAppear) origRoomInfoAppear(self, _cmd, animated);
}



static void (*origChatAppear)(id, SEL, BOOL);
static void newChatAppear(id self, SEL _cmd, BOOL animated) {
    if (origChatAppear) origChatAppear(self, _cmd, animated);
    @try {
        if (![self respondsToSelector:NSSelectorFromString(@"getChatUserName")]) return;
        id gid = [self performSelector:NSSelectorFromString(@"getChatUserName")];
        if (![gid isKindOfClass:NSString.class] || ![gid hasSuffix:@"@chatroom"]) return;
        NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName:@"com.llld.wechatplus"];
        NSMutableArray *list = [NSMutableArray arrayWithArray:[d arrayForKey:@"redGroupList"] ?: @[]];
        if (![list containsObject:gid]) {
            [list insertObject:gid atIndex:0];
            if (list.count > 30) {
                [list removeObjectsInRange:NSMakeRange(30, list.count - 30)];
            }
            [d setObject:list forKey:@"redGroupList"];
            [d synchronize];
        }
    } @catch (NSException *e) {}
}




static BOOL RPGarbled(NSString *str) {
    if (str == nil || str.length == 0) return YES;
    for (NSUInteger i = 0; i < str.length; i++) {
        unichar c = [str characterAtIndex:i];
        if (c == 0x7f || c == 0xfffd || c < 0x20) return YES;
    }
    return NO;
}


static id RPSessionMgr;

static void (*origSessionInit)(id, SEL);
static void newSessionInit(id self, SEL _cmd) {
    RPSessionMgr = self;
    if (origSessionInit) origSessionInit(self, _cmd);
}

@implementation RedPacketHooks

+ (void)installHooks {
    if (RPHooksInstalled) return;
    RPHooksInstalled = YES;

    Class msgMgr = NSClassFromString(@"CMessageMgr");
    if (msgMgr) {
        swizzleInstance(msgMgr, NSSelectorFromString(@"onNewSyncAddMessage:"), (IMP)newSyncAdd, (IMP *)&origSyncAdd);
        swizzleInstance(msgMgr, NSSelectorFromString(@"AsyncOnAddMsg:MsgWrap:"), (IMP)newAsyncAdd, (IMP *)&origAsyncAdd);
        swizzleInstance(msgMgr, NSSelectorFromString(@"AsyncOnAddMsgForSession:MsgWrap:"), (IMP)newAsyncAddSession, (IMP *)&origAsyncAddSession);
    }

    Class ctl = NSClassFromString(@"WCRedEnvelopesControlMgr");
    if (ctl) {
        swizzleInstance(ctl, NSSelectorFromString(@"startReceiveRedEnvelopesLogic:Data:"), (IMP)newRecv2, (IMP *)&origRecv2);
        swizzleInstance(ctl, NSSelectorFromString(@"startReceiveRedEnvelopesLogic:Data:Scene:"), (IMP)newRecv3, (IMP *)&origRecv3);
        swizzleInstance(ctl, NSSelectorFromString(@"startReceiveRedEnvelopesLogicByC2C:Data:"), (IMP)newRecvC2C, (IMP *)&origRecvC2C);
    }

    Class sm = NSClassFromString(@"MMSessionMgr");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        @try {
            NSMutableString *log = [NSMutableString string];
            [log appendFormat:@"MMSessionMgr exists=%d\n", sm != nil];
            [log appendFormat:@"RPSessionMgr captured=%d\n", RPSessionMgr != nil];
            if (sm) {
                unsigned int mc = 0;
                Method *methods = class_copyMethodList(sm, &mc);
                for (unsigned int i = 0; i < mc; i++) {
                    NSString *n = NSStringFromSelector(method_getName(methods[i]));
                    if ([n containsString:@"Session"]) [log appendFormat:@"sel %@\n", n];
                }
                free(methods);
            }
            // Dump CContactMgr ivars (name + type only, safe)
            Class cc = NSClassFromString(@"CContactMgr");
            if (cc) {
                unsigned int ic = 0;
                Ivar *ivars = class_copyIvarList(cc, &ic);
                for (unsigned int i = 0; i < ic; i++) {
                    NSString *iname = [NSString stringWithFormat:@"%s", ivar_getName(ivars[i])];
                    NSString *itype = [NSString stringWithUTF8String:ivar_getTypeEncoding(ivars[i])];
                    NSString *low = iname.lowercaseString;
                    if ([low containsString:@"contact"] || [low containsString:@"list"] || [low containsString:@"room"] || [low containsString:@"dic"]) {
                        [log appendFormat:@"ivar %@ type=%@\n", iname, itype];
                    }
                }
                free(ivars);
            }
            NSString *path = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/redpacket_session.txt"];
            [log writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
        } @catch (NSException *e) {}
    });

    Class cm = NSClassFromString(@"CContactMgr");
    if (cm) {
        swizzleInstance(cm, NSSelectorFromString(@"onServiceInit"), (IMP)newContactInit, (IMP *)&origContactInit);
;
    }

    Class chatCls = NSClassFromString(@"BaseMsgContentViewController");
    if (chatCls) {
        swizzleInstance(chatCls, @selector(viewDidAppear:), (IMP)newChatAppear, (IMP *)&origChatAppear);
    }

    Class roomInfo = NSClassFromString(@"ChatRoomInfoViewController");
    if (roomInfo) {
        swizzleInstance(roomInfo, @selector(viewDidAppear:), (IMP)newRoomInfoAppear, (IMP *)&origRoomInfoAppear);
    }
}

+ (void)registerIncoming:(id)wrap {
    RPRegisterIncoming(wrap);
}


+ (void)switchChanged:(UISwitch *)sender {
    UIView *bar = sender.superview;
    NSString *gid = objc_getAssociatedObject(bar, &RPCurrentGidKey);
    if (gid.length == 0) return;
    NSString *key = [@"redGroupEnabled_" stringByAppendingString:gid];
    NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName:@"com.llld.wechatplus"];
    [d setBool:sender.on forKey:key];
    [d synchronize];
}


+ (NSArray *)recentGroups {
    NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName:@"com.llld.wechatplus"];
    return [d arrayForKey:@"redGroupList"] ?: @[];
}

+ (NSString *)groupNameForGid:(NSString *)gid {
    if (gid.length == 0 || !RPContactMgr) return gid;
    @try {
        id contact = [RPContactMgr performSelector:NSSelectorFromString(@"getContactByName:") withObject:gid];
        if (!contact) return gid;
        NSArray *keys = @[@"m_nsRemark", @"m_nsNickName", @"m_nsAliasName", @"m_strNickName", @"m_nsDisplayName"];
        for (NSString *k in keys) {
            NSString *v = nil;
            @try { v = [contact valueForKey:k]; } @catch (NSException *e) {}
            if (!RPGarbled(v)) return v;
        }
    } @catch (NSException *e) {}
    return gid;
}

+ (BOOL)groupEnabledForGid:(NSString *)gid {
    if (gid.length == 0) return NO;
    NSString *key = [@"redGroupEnabled_" stringByAppendingString:gid];
    return [WeChatConfig boolForKey:key defaultValue:NO];
}

+ (void)setGroupEnabled:(BOOL)enabled forGid:(NSString *)gid {
    if (gid.length == 0) return;
    NSString *key = [@"redGroupEnabled_" stringByAppendingString:gid];
    NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName:@"com.llld.wechatplus"];
    [d setBool:enabled forKey:key];
    [d synchronize];
}


+ (NSArray *)allGroups {
    NSMutableOrderedSet *set = [NSMutableOrderedSet orderedSet];
    @try {
        if (RPContactMgr) {
            Class cls = object_getClass(RPContactMgr);
            unsigned int ic = 0;
            Ivar *ivars = class_copyIvarList(cls, &ic);
            for (unsigned int i = 0; i < ic; i++) {
                NSString *iname = [NSString stringWithFormat:@"%s", ivar_getName(ivars[i])];
                if (![iname isEqualToString:@"m_dicContacts"]) continue;
                id val = object_getIvar(RPContactMgr, ivars[i]);
                if (![val isKindOfClass:NSDictionary.class]) break;
                NSArray *keys = [val allKeys];
                for (NSString *key in keys) {
                    if ([key hasSuffix:@"@chatroom"]) [set addObject:key];
                }
                break;
            }
            free(ivars);
        }
    } @catch (NSException *e) {}
    // append recently visited groups too
    for (NSString *g in [self recentGroups]) [set addObject:g];
    return set.array;
}

@end
