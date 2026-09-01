#import "RedPacketHooks.h"
#import "Core/WeChatConfig.h"
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

static BOOL RPHooksInstalled;
static BOOL RPModuleReady;
static void RPWriteDebug(NSString *text);

// Recursively find a UIButton whose title is "开" and tap it.
static void RPTapOpenButtonInView(UIView *view, BOOL *done) {
    if (!view || *done) return;
    // Red packet receive page: its first UIButton is the "開" button.
    if ([NSStringFromClass([view class]) isEqualToString:@"WCRedEnvelopesReceiveHomeView"]) {
        for (UIView *sub in view.subviews) {
            if ([sub isKindOfClass:UIButton.class]) {
                *done = YES;
                [((UIButton *)sub) sendActionsForControlEvents:UIControlEventTouchUpInside];
                RPWriteDebug(@"STEP:TAPPED_OPEN_BUTTON (receive home button)\n");
                return;
            }
        }
    }
    if ([view isKindOfClass:UIButton.class]) {
        UIButton *btn = (UIButton *)view;
        NSString *title = [btn titleForState:UIControlStateNormal];
        if (title.length == 0) title = btn.titleLabel.text;
        if (title.length == 0) title = btn.titleLabel.attributedText.string;
        if ([title containsString:@"开"] || [title containsString:@"開"] || [title containsString:@"拆"]) {
            *done = YES;
            [btn sendActionsForControlEvents:UIControlEventTouchUpInside];
            RPWriteDebug(@"STEP:TAPPED_OPEN_BUTTON\n");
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
    RPWriteDebug(@"STEP:NO_OPEN_BUTTON\n");
    // Dump the view hierarchy of the top window to understand the page structure.
    @try {
        NSMutableString *dump = [NSMutableString string];
        __block void (^scan)(UIView *, int);
        scan = ^(UIView *view, int depth) {
            if (!view || depth > 6 || dump.length > 4000) return;
            NSString *cls = NSStringFromClass([view class]);
            NSString *info = @"";
            if ([view isKindOfClass:UIButton.class]) {
                UIButton *b = (UIButton *)view;
                NSString *t = [b titleForState:UIControlStateNormal];
                if (t.length == 0) t = b.titleLabel.text;
                info = [NSString stringWithFormat:@" title=%@", t ?: @"-"];
            } else if ([view isKindOfClass:UILabel.class]) {
                NSString *t = ((UILabel *)view).text;
                if (t.length > 0 && t.length <= 6) info = [NSString stringWithFormat:@" label=%@", t];
            }
            [dump appendFormat:@"%@%@%@\n", [@"" stringByPaddingToLength:depth*2 withString:@" " startingAtIndex:0], cls, info];
            for (UIView *sub in view.subviews) scan(sub, depth + 1);
        };
        for (UIWindow *window in windows) {
            if (!window || window.hidden) continue;
            [dump appendFormat:@"WINDOW %@\n", NSStringFromClass([window class])];
            scan(window, 1);
        }
        NSString *path = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/redpacket_ui_dump.txt"];
        [dump writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
    } @catch (NSException *e) {}
}


static id RPContactMgr;

static NSString *RPExtractSendID(NSString *content) {
    if (content.length == 0) return nil;
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"sendid=(\\d+)" options:0 error:nil];
    NSTextCheckingResult *m = [re firstMatchInString:content options:0 range:NSMakeRange(0, content.length)];
    if (m && [m rangeAtIndex:1].location != NSNotFound) {
        return [content substringWithRange:[m rangeAtIndex:1]];
    }
    return nil;
}

static NSString *RPExtractNativeUrl(NSString *content) {
    if (content.length == 0) return nil;
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"https?://[^<\\s\\]]+" options:0 error:nil];
    NSTextCheckingResult *m = [re firstMatchInString:content options:0 range:NSMakeRange(0, content.length)];
    if (m) {
        NSString *url = [content substringWithRange:m.range];
        url = [url stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        return url;
    }
    return nil;
}

static id RPSelfWxid(void) {
    @try {
        id mgr = RPContactMgr;
        if (!mgr) return nil;
        id contact = [mgr performSelector:NSSelectorFromString(@"getSelfContact")];
        return [contact valueForKey:@"m_nsUsr"];
    } @catch (NSException *e) { return nil; }
}

static void (*origContactInit)(id, SEL);
static void newContactInit(id self, SEL _cmd) {
    RPContactMgr = self;
    if (origContactInit) origContactInit(self, _cmd);
}


static id RPSavedMgr;
static id RPSavedChatVC;
static NSLock *RPLock;

static BOOL RPEnabled(void) {
    return [WeChatConfig boolForKey:@"redEnabled" defaultValue:NO];
}

static double RPDelay(void) {
    double d = [WeChatConfig doubleForKey:@"redDelay" defaultValue:0.5];
    if (d < 0.05) d = 0.05;
    if (d > 5.0) d = 5.0;
    return d;
}

static BOOL RPAutoOpen(void) {
    return [WeChatConfig boolForKey:@"redAutoOpen" defaultValue:YES];
}

// Is this message a red packet? (appmsg with wxpay/wcpay content)
static BOOL RPIsRedPacket(id wrap) {
    NSInteger type = [[wrap valueForKey:@"m_uiMessageType"] integerValue];
    if (type != 49) return NO; // only appmsg carries red packets
    NSString *content = nil;
    @try { content = [wrap valueForKey:@"m_nsContent"]; } @catch (NSException *e) {}
    if (content.length == 0) return NO;
    if ([content containsString:@"wxpay"] || [content containsString:@"wcpay"] ||
        [content containsString:@"hongbao"] || [content containsString:@"红包"]) {
        return YES;
    }
    return NO;
}

// ---- Probe: find the red packet open API on this WeChat build ----
static void RPWriteProbe(id wrap) {
    @try {
        NSMutableString *log = [NSMutableString string];
        [log appendFormat:@"type=%ld\n", (long)[[wrap valueForKey:@"m_uiMessageType"] integerValue]];
        NSString *content = nil;
        @try { content = [wrap valueForKey:@"m_nsContent"]; } @catch (NSException *e) {}
        [log appendFormat:@"content=%@\n", content.length > 400 ? [content substringToIndex:400] : content];

        NSArray *classes = @[@"RedEnvelopesMgr", @"WCRedEnvelopesLogic", @"WCRedEnvelopesControlMgr", @"MMRedEnvelopesMgr", @"RedPacketManager"];
        for (NSString *cn in classes) {
            Class c = NSClassFromString(cn);
            [log appendFormat:@"class %@ = %@\n", cn, c ? @"YES" : @"NO"];
            if (!c) continue;
            unsigned int mc = 0;
            Method *methods = class_copyMethodList(c, &mc);
            NSMutableArray *selNames = [NSMutableArray array];
            for (unsigned int i = 0; i < mc; i++) {
                [selNames addObject:NSStringFromSelector(method_getName(methods[i]))];
            }
            free(methods);
            for (NSString *sel in selNames) {
                if ([sel containsString:@"RedEnvelope"] || [sel containsString:@"redEnvelope"] ||
                    [sel containsString:@"OpenRed"] || [sel containsString:@"Receive"] ||
                    [sel containsString:@"openRed"] || [sel containsString:@"hongbao"]) {
                    [log appendFormat:@"  sel %@\n", sel];
                }
            }
        }
        // Instance accessors on the control mgr
        Class mgr = NSClassFromString(@"WCRedEnvelopesControlMgr");
        if (mgr) {
            unsigned int mc = 0;
            Method *methods = class_copyMethodList(object_getClass(mgr), &mc);
            NSMutableArray *classSels = [NSMutableArray array];
            for (unsigned int i = 0; i < mc; i++) {
                [classSels addObject:NSStringFromSelector(method_getName(methods[i]))];
            }
            free(methods);
            [log appendFormat:@"mgr class methods: %@\n", [classSels componentsJoinedByString:@", "]];
        }

        // Properties + init of the control data object
        Class dataCls = NSClassFromString(@"WCRedEnvelopesControlData");
        if (dataCls) {
            unsigned int pc = 0;
            objc_property_t *props = class_copyPropertyList(dataCls, &pc);
            NSMutableArray *propNames = [NSMutableArray array];
            for (unsigned int i = 0; i < pc; i++) {
                [propNames addObject:[NSString stringWithFormat:@"%s", property_getName(props[i])]];
            }
            free(props);
            [log appendFormat:@"controlData props: %@\n", [propNames componentsJoinedByString:@", "]];

            unsigned int mc = 0;
            Method *methods = class_copyMethodList(dataCls, &mc);
            NSMutableArray *dataSels = [NSMutableArray array];
            for (unsigned int i = 0; i < mc; i++) {
                NSString *n = NSStringFromSelector(method_getName(methods[i]));
                if ([n hasPrefix:@"init"] || [n containsString:@"URL"] || [n containsString:@"Url"] || [n containsString:@"data"] || [n containsString:@"Data"] || [n containsString:@"wrap"] || [n containsString:@"Wrap"]) {
                    [dataSels addObject:n];
                }
            }
            free(methods);
            [log appendFormat:@"controlData methods: %@\n", [dataSels componentsJoinedByString:@", "]];
        }
        NSString *probePath = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/redpacket_probe.txt"];
        [log writeToFile:probePath atomically:YES encoding:NSUTF8StringEncoding error:nil];
    } @catch (NSException *e) {}
}

// Find the current visible chat view controller (BaseMsgContentViewController).
static UIViewController *RPCurrentChatVC(void) {
    UIViewController *top = nil;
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
    return found ?: top;
}

// ---- Attempt to open the red packet ----
static void RPTryOpen(id wrap) {
    if (!RPEnabled() || !RPAutoOpen() || !RPIsRedPacket(wrap)) return;
    RPWriteProbe(wrap);
    RPWriteDebug(@"BEFORE_DISPATCH\n");
    dispatch_async(dispatch_get_main_queue(), ^{
        @try {
            RPWriteDebug(@"STEP:IN_BLOCK\n");
            id mgr = RPSavedMgr;
            RPWriteDebug([NSString stringWithFormat:@"STEP:mgr=%d class=%@\n", mgr != nil, mgr ? NSStringFromClass([mgr class]) : @"-"]);
            if (!mgr) { RPWriteDebug(@"STEP:no saved mgr (need manual open once)\n"); return; }

            id data = [[NSClassFromString(@"WCRedEnvelopesControlData") alloc] init];
            RPWriteDebug([NSString stringWithFormat:@"STEP:data=%d\n", data != nil]);
            if (!data) { RPWriteDebug(@"STEP:no data\n"); return; }
            [data setValue:wrap forKey:@"m_oSelectedMessageWrap"];
            NSString *content = nil;
            @try { content = [wrap valueForKey:@"m_nsContent"]; } @catch (NSException *e) {}
            NSString *sendid = RPExtractSendID(content);
            if (sendid.length) [data setValue:sendid forKey:@"m_nsSendID"];
            NSString *receiveid = RPSelfWxid();
            if (receiveid.length) [data setValue:receiveid forKey:@"m_nsReceiveID"];
            NSString *nativeUrl = RPExtractNativeUrl(content);
            if (nativeUrl.length) [data setValue:nativeUrl forKey:@"m_nsWCRedEnvelopesBrandMessageNativeUrl"];
            RPWriteDebug([NSString stringWithFormat:@"STEP:data enriched sendid=%@ recv=%@ url=%@\n", sendid.length?@"Y":@"-", receiveid.length?@"Y":@"-", nativeUrl.length?@"Y":@"-"]);

            UIViewController *chatVC = RPSavedChatVC ?: RPCurrentChatVC();
            RPWriteDebug([NSString stringWithFormat:@"STEP:chatVC=%d class=%@\n", chatVC != nil, chatVC ? NSStringFromClass([chatVC class]) : @"-"]);
            if (!chatVC) { RPWriteDebug(@"STEP:no chatVC\n"); return; }

            SEL sel = NSSelectorFromString(@"startReceiveRedEnvelopesLogic:Data:");
            BOOL resp = [mgr respondsToSelector:sel];
            RPWriteDebug([NSString stringWithFormat:@"STEP:responds=%d\n", resp]);
            if (!resp) { RPWriteDebug(@"STEP:no respond\n"); return; }
            RPWriteDebug(@"STEP:CALLING\n");
            ((void (*)(id, SEL, id, id))objc_msgSend)(mgr, sel, chatVC, data);
            RPWriteDebug(@"STEP:CALLED\n");
            // Wait for the receive page to appear, then auto-tap the "开" button (a few retries).
            for (int rp = 1; rp <= 3; rp++) {
                double rdelay = 2.0 * rp;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(rdelay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    RPTapOpenButton();
                });
            }
        } @catch (NSException *e) { RPWriteDebug([NSString stringWithFormat:@"STEP:EXCEPTION %@\n", e]); }
    });
}

static void RPWriteDebug(NSString *text) {
    @try {
        NSString *path = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/redpacket_open_debug.txt"];
        NSString *old = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];
        NSString *merged = old.length ? [old stringByAppendingString:text] : text;
        [merged writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
    } @catch (NSException *e) {}
}

static void RPRegisterIncoming(id wrap) {
    if (!RPEnabled()) return;
    if (!RPIsRedPacket(wrap)) return;
    [RPLock lock];
    RPTryOpen(wrap);
    [RPLock unlock];
}

#pragma mark - Swizzle helpers

static BOOL swizzleInstance(Class cls, SEL sel, IMP newImp, IMP *origOut) {
    if (!cls || !sel || !newImp || !origOut) return NO;
    Method mm = class_getInstanceMethod(cls, sel);
    if (!mm) return NO;
    *origOut = method_getImplementation(mm);
    method_setImplementation(mm, newImp);
    return YES;
}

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

#pragma mark - Call-chain probe (manual open)

static void RPProbeWrite(NSString *title, id self, NSArray *args) {
    @try {
        NSMutableString *log = [NSMutableString string];
        [log appendFormat:@"== %@ ==\n", title];
        [log appendFormat:@"self=%@\n", NSStringFromClass([self class])];
        for (NSUInteger i = 0; i < args.count; i++) {
            id a = args[i];
            NSString *cls = a ? NSStringFromClass([a class]) : @"nil";
            NSString *desc = a ? [a description] : @"nil";
            if (desc.length > 300) desc = [desc substringToIndex:300];
            [log appendFormat:@"arg%lu class=%@ desc=%@\n", (unsigned long)i, cls, desc];
        }
        [log appendFormat:@"stack=%@\n", [NSThread callStackSymbols]];
        NSString *probePath = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/redpacket_probe2.txt"];
        [log writeToFile:probePath atomically:YES encoding:NSUTF8StringEncoding error:nil];
    } @catch (NSException *e) {}
}

static void (*origRecv2)(id, SEL, id, id);
static void newRecv2(id self, SEL _cmd, id a1, id a2) {
    RPSavedMgr = self;
    if (a1) RPSavedChatVC = a1;
    RPProbeWrite(@"startReceiveRedEnvelopesLogic:Data:", self, @[a1, a2]);
    if (origRecv2) origRecv2(self, _cmd, a1, a2);
}

static void (*origRecv3)(id, SEL, id, id, id);
static void newRecv3(id self, SEL _cmd, id a1, id a2, id a3) {
    RPSavedMgr = self;
    if (a1) RPSavedChatVC = a1;
    RPProbeWrite(@"startReceiveRedEnvelopesLogic:Data:Scene:", self, @[a1, a2, a3]);
    if (origRecv3) origRecv3(self, _cmd, a1, a2, a3);
}

static void (*origRecvC2C)(id, SEL, id, id);
static void newRecvC2C(id self, SEL _cmd, id a1, id a2) {
    RPSavedMgr = self;
    if (a1) RPSavedChatVC = a1;
    RPProbeWrite(@"startReceiveRedEnvelopesLogicByC2C:Data:", self, @[a1, a2]);
    if (origRecvC2C) origRecvC2C(self, _cmd, a1, a2);
}

static void RPInstallCallChainProbe(void) {
    Class c = NSClassFromString(@"WCRedEnvelopesControlMgr");
    if (!c) return;
    swizzleInstance(c, NSSelectorFromString(@"startReceiveRedEnvelopesLogic:Data:"), (IMP)newRecv2, (IMP *)&origRecv2);
    swizzleInstance(c, NSSelectorFromString(@"startReceiveRedEnvelopesLogic:Data:Scene:"), (IMP)newRecv3, (IMP *)&origRecv3);
    swizzleInstance(c, NSSelectorFromString(@"startReceiveRedEnvelopesLogicByC2C:Data:"), (IMP)newRecvC2C, (IMP *)&origRecvC2C);
}

@implementation RedPacketHooks

+ (void)installHooks {
    if (RPHooksInstalled) return;
    RPHooksInstalled = YES;
    RPLock = [NSLock new];

    Class msgMgr = NSClassFromString(@"CMessageMgr");
    if (msgMgr) {
        swizzleInstance(msgMgr, NSSelectorFromString(@"onNewSyncAddMessage:"), (IMP)newSyncAdd, (IMP *)&origSyncAdd);
        swizzleInstance(msgMgr, NSSelectorFromString(@"AsyncOnAddMsg:MsgWrap:"), (IMP)newAsyncAdd, (IMP *)&origAsyncAdd);
        swizzleInstance(msgMgr, NSSelectorFromString(@"AsyncOnAddMsgForSession:MsgWrap:"), (IMP)newAsyncAddSession, (IMP *)&origAsyncAddSession);
    }
    Class cm = NSClassFromString(@"CContactMgr");
    if (cm) {
        swizzleInstance(cm, NSSelectorFromString(@"onServiceInit"), (IMP)newContactInit, (IMP *)&origContactInit);
    }

    // Detect module availability for the settings page status row.
    RPModuleReady = (NSClassFromString(@"RedEnvelopesMgr") != nil) ||
                    (NSClassFromString(@"WCRedEnvelopesLogic") != nil) ||
                    (NSClassFromString(@"WCRedEnvelopesControlMgr") != nil);
    RPInstallCallChainProbe();
}

+ (void)registerIncoming:(id)wrap {
    RPRegisterIncoming(wrap);
}

+ (BOOL)moduleReady {
    return RPModuleReady;
}

@end
