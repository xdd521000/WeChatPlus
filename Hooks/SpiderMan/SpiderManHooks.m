#import "SpiderManHooks.h"
#import "Core/WeChatConfig.h"
#import "MJRenderer.h"
#import <objc/runtime.h>
#import <objc/message.h>
#import <QuartzCore/QuartzCore.h>

#pragma mark - State

static char MJIncomingCheckPendingKey;
static char MJOutgoingTimestampKey;
static NSMutableDictionary<NSString *, NSNumber *> *MJPendingIncoming;
static NSMutableDictionary<NSString *, NSNumber *> *MJConsumedIncoming;
static NSLock *MJIncomingLock;
static NSHashTable<UIView *> *MJVisibleMessageCells;
static BOOL MJObserversInstalled;

static id MJValue(id object, NSString *key) {
    if (!object || key.length == 0) return nil;
    @try {
        return [object valueForKey:key];
    } @catch (__unused NSException *exception) {
        return nil;
    }
}

static NSString *MJString(id value) {
    if ([value isKindOfClass:NSString.class]) return value;
    if ([value respondsToSelector:@selector(stringValue)]) return [value stringValue];
    return nil;
}

static BOOL MJEnabled(void) {
    return [WeChatConfig boolForKey:@"mjEnabled" defaultValue:NO];
}

static NSString *MJCommand(void) {
    NSString *cmd = [WeChatConfig stringForKey:@"mjCommand" defaultValue:@"mj"];
    if (cmd.length == 0) cmd = @"mj";
    return cmd;
}

#pragma mark - Message inspection

static NSString *MJCurrentUser(void) {
    Class centerClass = NSClassFromString(@"MMServiceCenter");
    Class contactClass = NSClassFromString(@"CContactMgr");
    SEL defaultSelector = NSSelectorFromString(@"defaultCenter");
    SEL serviceSelector = NSSelectorFromString(@"getService:");
    SEL selfSelector = NSSelectorFromString(@"getSelfContact");
    if (!centerClass || !contactClass || ![centerClass respondsToSelector:defaultSelector]) return nil;
    id center = ((id (*)(id, SEL))objc_msgSend)(centerClass, defaultSelector);
    if (!center || ![center respondsToSelector:serviceSelector]) return nil;
    id manager = ((id (*)(id, SEL, Class))objc_msgSend)(center, serviceSelector, contactClass);
    if (!manager || ![manager respondsToSelector:selfSelector]) return nil;
    id contact = ((id (*)(id, SEL))objc_msgSend)(manager, selfSelector);
    for (NSString *key in @[@"m_nsUsr", @"m_nsUserName", @"username", @"userName"]) {
        NSString *value = MJString(MJValue(contact, key));
        if (value.length > 0) return value;
    }
    return nil;
}

static NSString *MJTextFromWrap(id wrap) {
    NSString *text = MJString(MJValue(wrap, @"m_nsContent"));
    if (text.length == 0) return @"";
    NSRange separator = [text rangeOfString:@":\n"];
    if (separator.location != NSNotFound && separator.location < 96) {
        NSString *prefix = [text substringToIndex:separator.location];
        if ([prefix hasPrefix:@"wxid_"] || [prefix containsString:@"@"] || prefix.length >= 5) {
            text = [text substringFromIndex:NSMaxRange(separator)];
        }
    }
    return text;
}

// Matches exact repeat of the configured command, e.g. "mj", "mjmj", "mjmjmj"...
static BOOL MJMatches(id object) {
    NSString *text = [object isKindOfClass:NSString.class] ? object : MJTextFromWrap(object);
    NSString *cmd = MJCommand();
    NSUInteger step = cmd.length;
    if (text.length < step || text.length % step != 0) return NO;
    for (NSUInteger index = 0; index < text.length; index += step) {
        NSString *part = [text substringWithRange:NSMakeRange(index, step)];
        if ([part caseInsensitiveCompare:cmd] != NSOrderedSame) return NO;
    }
    return YES;
}

static BOOL MJIncomingWrap(id wrap) {
    NSString *current = MJCurrentUser();
    NSString *from = MJString(MJValue(wrap, @"m_nsFromUsr"));
    NSString *real = MJString(MJValue(wrap, @"m_nsRealChatUsr"));
    if (current.length == 0 || (from.length == 0 && real.length == 0)) return NO;
    return ![from isEqualToString:current] && ![real isEqualToString:current];
}

static NSArray<NSString *> *MJMessageIdentities(id wrap) {
    if (!wrap) return @[];
    NSMutableOrderedSet<NSString *> *identities = [NSMutableOrderedSet orderedSet];
    SEL combinedSelector = NSSelectorFromString(@"combineChatNameWithLocalId");
    if ([wrap respondsToSelector:combinedSelector]) {
        id combined = ((id (*)(id, SEL))objc_msgSend)(wrap, combinedSelector);
        if ([combined isKindOfClass:NSString.class] && [combined length] > 0) {
            [identities addObject:[@"combined:" stringByAppendingString:combined]];
        }
    }

    NSString *chatName = nil;
    SEL chatSelector = NSSelectorFromString(@"GetChatName");
    if ([wrap respondsToSelector:chatSelector]) {
        id value = ((id (*)(id, SEL))objc_msgSend)(wrap, chatSelector);
        if ([value isKindOfClass:NSString.class]) chatName = value;
    }
    unsigned long long localID = [MJValue(wrap, @"m_uiMesLocalID") unsignedLongLongValue];
    long long serverID = [MJValue(wrap, @"m_n64MesSvrID") longLongValue];
    if (chatName.length > 0 && localID > 0) {
        [identities addObject:[NSString stringWithFormat:@"local:%@:%llu", chatName, localID]];
    }
    if (chatName.length > 0 && serverID != 0) {
        [identities addObject:[NSString stringWithFormat:@"server:%@:%lld", chatName, serverID]];
    }
    return identities.array;
}

static void MJPruneIncomingLocked(NSTimeInterval now) {
    const NSTimeInterval pendingTTL = 600.0;
    const NSTimeInterval consumedTTL = 600.0;
    for (NSString *key in MJPendingIncoming.allKeys) {
        if (now - MJPendingIncoming[key].doubleValue > pendingTTL) [MJPendingIncoming removeObjectForKey:key];
    }
    for (NSString *key in MJConsumedIncoming.allKeys) {
        if (now - MJConsumedIncoming[key].doubleValue > consumedTTL) [MJConsumedIncoming removeObjectForKey:key];
    }
    const NSUInteger maximumPendingIdentities = 384;
    if (MJPendingIncoming.count > maximumPendingIdentities) {
        NSArray<NSString *> *oldestFirst = [MJPendingIncoming keysSortedByValueUsingSelector:@selector(compare:)];
        NSUInteger excess = MJPendingIncoming.count - maximumPendingIdentities;
        for (NSUInteger index = 0; index < excess; index++) {
            [MJPendingIncoming removeObjectForKey:oldestFirst[index]];
        }
    }
}

static void MJRegisterIncoming(id wrap) {
    if (!MJEnabled() ||
        [MJValue(wrap, @"m_uiMessageType") integerValue] != 1 ||
        !MJIncomingWrap(wrap) || !MJMatches(wrap)) return;
    NSArray<NSString *> *identities = MJMessageIdentities(wrap);
    if (identities.count == 0) return;

    [MJIncomingLock lock];
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    MJPruneIncomingLocked(now);
    for (NSString *identity in identities) {
        if (MJConsumedIncoming[identity]) {
            [MJIncomingLock unlock];
            return;
        }
    }
    for (NSString *identity in identities) MJPendingIncoming[identity] = @(now);
    [MJIncomingLock unlock];
}

static BOOL MJConsumeIncoming(id wrap) {
    NSArray<NSString *> *identities = MJMessageIdentities(wrap);
    if (identities.count == 0 || !MJIncomingLock) return NO;
    [MJIncomingLock lock];
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    MJPruneIncomingLocked(now);
    BOOL pending = NO;
    for (NSString *identity in identities) {
        if (MJPendingIncoming[identity]) { pending = YES; break; }
    }
    if (pending) {
        for (NSString *identity in identities) {
            [MJPendingIncoming removeObjectForKey:identity];
            MJConsumedIncoming[identity] = @(now);
        }
    }
    [MJIncomingLock unlock];
    return pending;
}

static void MJTriggerOutgoing(id sender, id text) {
    if (!MJMatches(text) || !MJEnabled()) return;
    CFTimeInterval now = CACurrentMediaTime();
    NSNumber *previous = objc_getAssociatedObject(sender, &MJOutgoingTimestampKey);
    if (previous && now - previous.doubleValue < 0.5) return;
    objc_setAssociatedObject(sender, &MJOutgoingTimestampKey, @(now), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    MJPlayEasterEgg();
}

#pragma mark - Cell visibility trigger

static id MJMessageWrapForCell(id cell) {
    id viewModel = MJValue(cell, @"viewModel") ?: MJValue(cell, @"m_viewModel");
    id wrap = MJValue(viewModel, @"messageWrap") ?: MJValue(viewModel, @"m_messageWrap") ?:
              MJValue(viewModel, @"msgWrap") ?: MJValue(viewModel, @"wrap");
    if (wrap) return wrap;
    id parentModel = MJValue(viewModel, @"parentModel");
    return MJValue(parentModel, @"messageWrap") ?: MJValue(parentModel, @"m_messageWrap") ?:
           MJValue(parentModel, @"msgWrap") ?: MJValue(parentModel, @"wrap");
}

static BOOL MJCellIsVisibleInForeground(UIView *cell) {
    UIWindow *window = cell.window;
    UIApplication *application = UIApplication.sharedApplication;
    if (!window || window.hidden || window.alpha <= 0.0 ||
        application.applicationState != UIApplicationStateActive ||
        (window.windowScene && window.windowScene.activationState != UISceneActivationStateForegroundActive)) {
        return NO;
    }
    for (UIView *view = cell; view; view = view.superview) {
        if (view.hidden || view.alpha <= 0.0) return NO;
    }
    CGRect visibleRect = [cell convertRect:cell.bounds toView:window];
    for (UIView *view = cell; view; view = view.superview) {
        if (view.clipsToBounds) {
            visibleRect = CGRectIntersection(visibleRect, [view convertRect:view.bounds toView:window]);
            if (CGRectIsEmpty(visibleRect)) return NO;
        }
    }
    return CGRectIntersectsRect(visibleRect, window.bounds);
}

static void MJCheckIncomingCell(UIView *cell) {
    if (!MJCellIsVisibleInForeground(cell) || !MJEnabled()) return;
    id wrap = MJMessageWrapForCell(cell);
    if ([MJValue(wrap, @"m_uiMessageType") integerValue] != 1 ||
        !MJIncomingWrap(wrap) || !MJMatches(wrap)) return;
    if (MJConsumeIncoming(wrap)) MJPlayEasterEgg();
}

static void MJScheduleIncomingCellCheck(UIView *cell) {
    if (!cell || [objc_getAssociatedObject(cell, &MJIncomingCheckPendingKey) boolValue]) return;
    objc_setAssociatedObject(cell, &MJIncomingCheckPendingKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIView *weakCell = cell;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIView *strongCell = weakCell;
        if (!strongCell) return;
        if (strongCell.window) [MJVisibleMessageCells addObject:strongCell];
        MJCheckIncomingCell(strongCell);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.08 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            UIView *delayedCell = weakCell;
            if (!delayedCell) return;
            objc_setAssociatedObject(delayedCell, &MJIncomingCheckPendingKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            MJCheckIncomingCell(delayedCell);
        });
    });
}

#pragma mark - Swizzle helpers

static BOOL swizzleInstance(Class cls, SEL sel, IMP newImp, IMP *origOut) {
    if (!cls || !sel || !newImp || !origOut) return NO;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return NO;
    *origOut = method_getImplementation(m);
    method_setImplementation(m, newImp);
    return YES;
}

static void (*origSendText)(id, SEL, id);
static void newSendText(id self, SEL _cmd, id text) {
    if (origSendText) origSendText(self, _cmd, text);
    MJTriggerOutgoing(self, text);
}

static void (*origSendTextReply)(id, SEL, id, id, BOOL);
static void newSendTextReply(id self, SEL _cmd, id text, id replyingMessage, BOOL isPasted) {
    if (origSendTextReply) origSendTextReply(self, _cmd, text, replyingMessage, isPasted);
    MJTriggerOutgoing(self, text);
}

static void (*origSyncAdd)(id, SEL, id);
static void newSyncAdd(id self, SEL _cmd, id wrap) {
    MJRegisterIncoming(wrap);
    if (origSyncAdd) origSyncAdd(self, _cmd, wrap);
}

static void (*origPreAdd)(id, SEL, id, id);
static void newPreAdd(id self, SEL _cmd, id first, id second) {
    MJRegisterIncoming(second ?: first);
    if (origPreAdd) origPreAdd(self, _cmd, first, second);
}

static void (*origAsyncAdd)(id, SEL, id, id);
static void newAsyncAdd(id self, SEL _cmd, id first, id second) {
    MJRegisterIncoming(second ?: first);
    if (origAsyncAdd) origAsyncAdd(self, _cmd, first, second);
}

static void (*origAsyncAddSession)(id, SEL, id, id);
static void newAsyncAddSession(id self, SEL _cmd, id session, id wrap) {
    MJRegisterIncoming(wrap ?: session);
    if (origAsyncAddSession) origAsyncAddSession(self, _cmd, session, wrap);
}

static void (*origAsyncAddSessionNotify)(id, SEL, id, id, BOOL);
static void newAsyncAddSessionNotify(id self, SEL _cmd, id session, id wrap, BOOL notify) {
    MJRegisterIncoming(wrap ?: session);
    if (origAsyncAddSessionNotify) origAsyncAddSessionNotify(self, _cmd, session, wrap, notify);
}

static void (*origSetViewModel)(id, SEL, id);
static void newSetViewModel(id self, SEL _cmd, id viewModel) {
    if (origSetViewModel) origSetViewModel(self, _cmd, viewModel);
    MJScheduleIncomingCellCheck((UIView *)self);
}

static void (*origUpdateStatus)(id, SEL);
static void newUpdateStatus(id self, SEL _cmd) {
    if (origUpdateStatus) origUpdateStatus(self, _cmd);
    MJScheduleIncomingCellCheck((UIView *)self);
}

static void (*origUpdateNodeStatus)(id, SEL);
static void newUpdateNodeStatus(id self, SEL _cmd) {
    if (origUpdateNodeStatus) origUpdateNodeStatus(self, _cmd);
    MJScheduleIncomingCellCheck((UIView *)self);
}

static void (*origDidMoveToWindow)(id, SEL);
static void newDidMoveToWindow(id self, SEL _cmd) {
    if (origDidMoveToWindow) origDidMoveToWindow(self, _cmd);
    UIView *cell = (UIView *)self;
    if (cell.window) MJScheduleIncomingCellCheck(cell);
    else [MJVisibleMessageCells removeObject:cell];
}

#pragma mark - Public API

@implementation SpiderManHooks

+ (void)installHooks {
    static BOOL stateReady = NO;
    static BOOL logicHooked = NO;
    static BOOL msgMgrHooked = NO;
    static BOOL cellHooked = NO;
    if (!stateReady) {
        MJIncomingLock = [NSLock new];
        MJPendingIncoming = [NSMutableDictionary dictionary];
        MJConsumedIncoming = [NSMutableDictionary dictionary];
        MJVisibleMessageCells = [NSHashTable weakObjectsHashTable];
        stateReady = YES;
    }

    // Outgoing text send entry.
    if (!logicHooked) {
        Class logic = NSClassFromString(@"BaseMsgContentLogicController");
        if (logic) {
            BOOL a = swizzleInstance(logic, NSSelectorFromString(@"SendTextMessage:"), (IMP)newSendText, (IMP *)&origSendText);
            BOOL b = swizzleInstance(logic, NSSelectorFromString(@"SendTextMessage:replyingMessage:isPasted:"), (IMP)newSendTextReply, (IMP *)&origSendTextReply);
            logicHooked = a || b;
        }
    }

    // Incoming messages (AddMsg:MsgWrap: is merged in Tweak.m to avoid clobbering pat logic).
    if (!msgMgrHooked) {
        Class msgMgr = NSClassFromString(@"CMessageMgr");
        if (msgMgr) {
            BOOL a = swizzleInstance(msgMgr, NSSelectorFromString(@"onNewSyncAddMessage:"), (IMP)newSyncAdd, (IMP *)&origSyncAdd);
            BOOL b = swizzleInstance(msgMgr, NSSelectorFromString(@"AsyncOnPreAddMsg:MsgWrap:"), (IMP)newPreAdd, (IMP *)&origPreAdd);
            BOOL c = swizzleInstance(msgMgr, NSSelectorFromString(@"AsyncOnAddMsg:MsgWrap:"), (IMP)newAsyncAdd, (IMP *)&origAsyncAdd);
            BOOL d = swizzleInstance(msgMgr, NSSelectorFromString(@"AsyncOnAddMsgForSession:MsgWrap:"), (IMP)newAsyncAddSession, (IMP *)&origAsyncAddSession);
            BOOL e = swizzleInstance(msgMgr, NSSelectorFromString(@"AsyncOnAddMsgForSession:MsgWrap:NewMsgArriveNotify:"), (IMP)newAsyncAddSessionNotify, (IMP *)&origAsyncAddSessionNotify);
            msgMgrHooked = a || b || c || d || e;
        }
    }

    // Message cell visibility trigger.
    if (!cellHooked) {
        Class cell = NSClassFromString(@"CommonMessageCellView");
        if (cell) {
            BOOL a = swizzleInstance(cell, NSSelectorFromString(@"setViewModel:"), (IMP)newSetViewModel, (IMP *)&origSetViewModel);
            BOOL b = swizzleInstance(cell, NSSelectorFromString(@"updateStatus"), (IMP)newUpdateStatus, (IMP *)&origUpdateStatus);
            BOOL c = swizzleInstance(cell, NSSelectorFromString(@"updateNodeStatus"), (IMP)newUpdateNodeStatus, (IMP *)&origUpdateNodeStatus);
            BOOL d = swizzleInstance(cell, NSSelectorFromString(@"didMoveToWindow"), (IMP)newDidMoveToWindow, (IMP *)&origDidMoveToWindow);
            cellHooked = a || b || c || d;
        }
    }

    [self installObservers];
}

+ (void)installObservers {
    static BOOL observersInstalled = NO;
    if (observersInstalled) return;
    observersInstalled = YES;
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification
                                                   object:nil
                                                    queue:NSOperationQueue.mainQueue
                                               usingBlock:^(__unused NSNotification *note) {
        for (UIView *cell in MJVisibleMessageCells.allObjects) {
            MJScheduleIncomingCellCheck(cell);
        }
    }];
    // Silent asset pre-download when the master switch is on and assets are missing.
    dispatch_async(dispatch_get_main_queue(), ^{
        if (MJEnabled() && ![self assetsReady]) {
            [self ensureAssets];
        }
    });
}

+ (void)registerIncoming:(id)wrap {
    MJRegisterIncoming(wrap);
}

+ (BOOL)assetsReady {
    return MJAlphaAssetsReady();
}

+ (void)ensureAssets {
    MJEnsureAssetsReady(nil);
}

+ (void)deleteAssets {
    MJDeleteLocalAssets();
}

@end
