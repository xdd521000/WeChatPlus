#import "RedPacketHooks.h"
#import "Core/WeChatConfig.h"
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

static BOOL RPHooksInstalled;
static BOOL RPModuleReady;
static id RPSavedMgr;
static id RPSavedChatVC;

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

// Auto-grab: open receive page then tap 開.
static void RPTryOpen(id wrap) {
    if (!RPEnabled() || !RPAutoOpen() || !RPIsRedPacket(wrap)) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        @try {
            id mgr = RPSavedMgr;
            UIViewController *chatVC = RPSavedChatVC ?: RPCurrentChatVC();
            if (!mgr || !chatVC) return;
            id data = [[NSClassFromString(@"WCRedEnvelopesControlData") alloc] init];
            if (!data) return;
            [data setValue:wrap forKey:@"m_oSelectedMessageWrap"];
            SEL sel = NSSelectorFromString(@"startReceiveRedEnvelopesLogic:Data:");
            if (![mgr respondsToSelector:sel]) return;
            ((void (*)(id, SEL, id, id))objc_msgSend)(mgr, sel, chatVC, data);
            for (int rp = 1; rp <= 3; rp++) {
                double rdelay = 1.2 * rp;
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

    RPModuleReady = (NSClassFromString(@"WCRedEnvelopesControlMgr") != nil);
}

+ (void)registerIncoming:(id)wrap {
    RPRegisterIncoming(wrap);
}

+ (BOOL)moduleReady {
    return RPModuleReady;
}

@end
