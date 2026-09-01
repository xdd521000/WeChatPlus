#import "AnonymousAtHooks.h"
#import "Core/WeChatConfig.h"
#import <objc/runtime.h>
#import <objc/message.h>
#import <UIKit/UIKit.h>

static BOOL AAHooksInstalled;

static id AAContactMgr;

static NSString *AASelfWxid(void) {
    @try {
        if (!AAContactMgr) return nil;
        id contact = [AAContactMgr performSelector:NSSelectorFromString(@"getSelfContact")];
        return [contact valueForKey:@"m_nsUsr"];
    } @catch (NSException *e) { return nil; }
}

static BOOL AAGarbled(NSString *s) {
    if (s == nil || s.length == 0) return YES;
    for (NSUInteger i = 0; i < s.length; i++) {
        unichar c = [s characterAtIndex:i];
        if (c == 0x7f || c == 0xfffd || c < 0x20) return YES;
    }
    return NO;
}

static NSString *AANicknameForWxid(NSString *wxid) {
    if (wxid.length == 0 || !AAContactMgr) return nil;
    @try {
        id contact = [AAContactMgr performSelector:NSSelectorFromString(@"getContactByName:") withObject:wxid];
        if (!contact) return wxid;
        NSArray *keys = @[@"m_nsRemark", @"m_nsNickName", @"m_nsAliasName", @"m_strNickName", @"m_nsDisplayName", @"m_nsUsr"];
        for (NSString *k in keys) {
            NSString *v = nil;
            @try { v = [contact valueForKey:k]; } @catch (NSException *e) {}
            if (!AAGarbled(v)) return v;
        }
        NSArray *sels = @[@"getContactDisplayName", @"getDisplayName", @"displayName", @"getNickName", @"getUserName"];
        for (NSString *sn in sels) {
            SEL sel = NSSelectorFromString(sn);
            if ([contact respondsToSelector:sel]) {
                id v = [contact performSelector:sel];
                if ([v isKindOfClass:NSString.class] && !AAGarbled(v)) return v;
            }
        }
        return wxid;
    } @catch (NSException *e) { return nil; }
}

static void (*origAAContactInit)(id, SEL);
static void newAAContactInit(id self, SEL _cmd) {
    AAContactMgr = self;
    if (origAAContactInit) origAAContactInit(self, _cmd);
}


static void AALogOutgoing(id wrap);

static id AALastMessage;

static UIViewController *AACurrentChatVC(void) {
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

static void AARegisterIncoming(id wrap) {
    if (!wrap) return;
    AALogOutgoing(wrap);
    NSInteger type = 0;
    @try { type = [[wrap valueForKey:@"m_uiMessageType"] integerValue]; } @catch (NSException *e) {}
    if (type == 1 || type == 49 || type == 3) {
        AALastMessage = wrap;
    }
}


static void AAWriteLog(NSString *text) {
    @try {
        NSString *path = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/anonymous_at_probe.txt"];
        NSString *old = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];
        NSString *merged = old.length ? [old stringByAppendingString:text] : text;
        [merged writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
    } @catch (NSException *e) {}
}

// Probe: log outgoing text messages (to capture the @所有人 content format).
static void AALogOutgoing(id wrap) {
    @try {
        NSInteger type = [[wrap valueForKey:@"m_uiMessageType"] integerValue];
        if (type != 1) return;
        NSString *content = [wrap valueForKey:@"m_nsContent"];
        if (content.length == 0) return;
        if ([content containsString:@"@"] || [content containsString:@"all"] || [content containsString:@"全体"]) {
            NSMutableString *log = [NSMutableString string];
            [log appendFormat:@"== OUTGOING TEXT ==\n"];
            [log appendFormat:@"content=%@\n", content];
            NSString *path = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/atall_probe.txt"];
            [log writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
        }
    } @catch (NSException *e) {}
}

static BOOL swizzleInstance(Class cls, SEL sel, IMP newImp, IMP *origOut) {
    if (!cls || !sel || !newImp || !origOut) return NO;
    Method mm = class_getInstanceMethod(cls, sel);
    if (!mm) return NO;
    *origOut = method_getImplementation(mm);
    method_setImplementation(mm, newImp);
    return YES;
}

static void (*origAsyncSend)(id, SEL, id, id, id, BOOL);
static void newAsyncSend(id self, SEL _cmd, id text, id replyingMsg, id referPartialInfo, BOOL isPasted) {
    id newText = text;
    @try {
        if (replyingMsg && [text isKindOfClass:NSString.class]) {
            NSString *cmd = [WeChatConfig stringForKey:@"atAnonymousCommand" defaultValue:@"匿名艾特"];
            BOOL enabled = [WeChatConfig boolForKey:@"atAnonymousEnabled" defaultValue:NO];
            NSString *t = (NSString *)text;
            if (enabled && cmd.length > 0 && [t hasPrefix:cmd]) {
                NSString *from = nil;
                @try { from = [replyingMsg valueForKey:@"m_nsRealChatUsr"]; } @catch (NSException *e) {}
                if (from.length == 0) {
                    @try { from = [replyingMsg valueForKey:@"m_nsFromUsr"]; } @catch (NSException *e) {}
                }
                NSString *selfWxid = AASelfWxid();
                if (from.length && ![from isEqualToString:selfWxid]) {
                    NSString *nick = AANicknameForWxid(from);
                    NSString *rest = [[t substringFromIndex:cmd.length] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                    NSMutableString *nt = [NSMutableString string];
                    if (nick.length && !AAGarbled(nick)) [nt appendFormat:@"@%@\u2005", nick];
                    [nt appendString:rest];
                    newText = nt;
                    AAWriteLog([NSString stringWithFormat:@"== REWRITE QUOTE AT: %@ ==\n", newText]);
                }
            }
        }
    } @catch (NSException *e) {}
    if (origAsyncSend) origAsyncSend(self, _cmd, newText, replyingMsg, referPartialInfo, isPasted);
}

@implementation AnonymousAtHooks

+ (void)installHooks {
    if (AAHooksInstalled) return;
    AAHooksInstalled = YES;
    Class logic = NSClassFromString(@"BaseMsgContentViewController");
    if (logic) {
        swizzleInstance(logic, NSSelectorFromString(@"AsyncSendMessage:replyingMsg:referPartialInfo:isPasted:"), (IMP)newAsyncSend, (IMP *)&origAsyncSend);
    }
    Class cm = NSClassFromString(@"CContactMgr");
    if (cm) {
        swizzleInstance(cm, NSSelectorFromString(@"onServiceInit"), (IMP)newAAContactInit, (IMP *)&origAAContactInit);
    }
    // Dump send/quote related methods of the chat controller once.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        @try {
            Class c = NSClassFromString(@"BaseMsgContentViewController");
            if (!c) return;
            NSMutableString *log = [NSMutableString string];
            unsigned int mc = 0;
            Method *methods = class_copyMethodList(c, &mc);
            NSMutableArray *all = [NSMutableArray array];
            for (unsigned int i = 0; i < mc; i++) {
                [all addObject:NSStringFromSelector(method_getName(methods[i]))];
            }
            free(methods);
            for (NSString *sel in all) {
                NSString *lower = sel.lowercaseString;
                if ([lower containsString:@"send"] || [lower containsString:@"quote"] || [lower containsString:@"reply"] || [lower containsString:@"at"]) {
                    [log appendFormat:@"%@\n", sel];
                }
            }
            NSString *path = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/anonymous_at_probe.txt"];
            [log writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
        } @catch (NSException *e) {}
    });
}


+ (void)registerIncoming:(id)wrap {
    AARegisterIncoming(wrap);
}

+ (void)triggerQuoteInChat:(id)chatVC text:(NSString *)text {
    if (!chatVC || !AALastMessage) return;
    @try {
        // Quote the message and at its sender (single @).
        NSString *prefix = @"";
        NSString *from = nil;
        @try { from = [AALastMessage valueForKey:@"m_nsFromUsr"]; } @catch (NSException *e) {}
        NSString *selfWxid = AASelfWxid();
        if (from.length && ![from isEqualToString:selfWxid]) {
            NSString *nick = AANicknameForWxid(from);
            if (nick.length) prefix = [@"@" stringByAppendingString:nick];
        }
        NSString *finalText = @"";
        if (prefix.length) finalText = [prefix stringByAppendingString:@"\u2005"];
        if (text.length) finalText = [finalText stringByAppendingString:text];
        AAWriteLog([NSString stringWithFormat:@"== QUOTE AT TEXT=%@ ==\n", finalText]);
        SEL sel = NSSelectorFromString(@"AsyncSendMessage:replyingMsg:referPartialInfo:isPasted:");
        if (![chatVC respondsToSelector:sel]) return;
        ((void (*)(id, SEL, id, id, id, BOOL))objc_msgSend)(chatVC, sel, finalText, AALastMessage, nil, NO);
        AAWriteLog(@"== TRIGGERED QUOTE SEND ==\n");
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self showAtAllSuccessInChat:chatVC];
        });
    } @catch (NSException *e) {}
}

+ (UIViewController *)currentChatVC {
    return AACurrentChatVC();
}


+ (void)triggerAtAllInChat:(id)chatVC text:(NSString *)text {
    if (!chatVC) return;
    @try {
        // content: "@所有人\u2005" + text
        NSString *atAll = [[@"@所有人\u2005" stringByAppendingString:text ?: @""] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        SEL sel = NSSelectorFromString(@"AsyncSendMessage:replyingMsg:referPartialInfo:isPasted:");
        if ([chatVC respondsToSelector:sel]) {
            ((void (*)(id, SEL, id, id, id, BOOL))objc_msgSend)(chatVC, sel, atAll, nil, nil, NO);
            AAWriteLog(@"== TRIGGERED AT-ALL SEND ==\n");
        }
        // Show "at all success" tip below the message (system message type 10000).
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self showAtAllSuccessInChat:chatVC];
        });
    } @catch (NSException *e) {}
}

+ (void)showAtAllSuccessInChat:(id)chatVC {
    if (![WeChatConfig boolForKey:@"atAllSuccessTip" defaultValue:YES]) return;
    // Local-only toast (only the current user sees it), not sent to the group.
    @try {
        UIViewController *presenter = chatVC;
        if (!presenter) {
            presenter = [self currentChatVC];
        }
        if (!presenter || presenter.presentedViewController) return;
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"@全体成功"
                                                                       message:@"已发送 @所有人 消息"
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
        [presenter presentViewController:alert animated:YES completion:nil];
        AAWriteLog(@"== AT-ALL LOCAL TIP SHOWN ==\n");
    } @catch (NSException *e) {}
}


+ (void)triggerSmartInChat:(id)chatVC text:(NSString *)text {
    if (!chatVC) return;
    @try {
        NSString *from = nil;
        if (AALastMessage) {
            @try { from = [AALastMessage valueForKey:@"m_nsFromUsr"]; } @catch (NSException *e) {}
        }
        NSString *selfWxid = AASelfWxid();
        BOOL someoneElse = from.length && ![from isEqualToString:selfWxid];
        AAWriteLog([NSString stringWithFormat:@"== SMART from=%@ self=%@ someoneElse=%d ==\n", from ?: @"-", selfWxid ?: @"-", someoneElse]);
        if (someoneElse) {
            // Quote the message and at its sender (use WeChat's SendTextMessage reply path).
            NSString *prefix = @"";
            NSString *nick = AANicknameForWxid(from);
            if (nick.length) prefix = [@"@" stringByAppendingString:nick];
            NSString *finalText = @"";
            if (prefix.length) finalText = [prefix stringByAppendingString:@"\u2005"];
            if (text.length) finalText = [finalText stringByAppendingString:text];
            SEL sel = NSSelectorFromString(@"SendTextMessage:replyingMessage:isPasted:");
            if ([chatVC respondsToSelector:sel]) {
                ((void (*)(id, SEL, id, id, BOOL))objc_msgSend)(chatVC, sel, finalText, AALastMessage, NO);
                AAWriteLog([NSString stringWithFormat:@"== QUOTE AT SENT: %@ ==\n", finalText]);
            } else {
                SEL sel2 = NSSelectorFromString(@"AsyncSendMessage:replyingMsg:referPartialInfo:isPasted:");
                if ([chatVC respondsToSelector:sel2]) {
                    ((void (*)(id, SEL, id, id, id, BOOL))objc_msgSend)(chatVC, sel2, finalText, AALastMessage, nil, NO);
                }
            }
        } else {
            // At all (use SendTextMessage so WeChat parses the @所有人 mark).
            NSString *atAll = @"@所有人\u2005";
            if (text.length) atAll = [atAll stringByAppendingString:text];
            SEL sel = NSSelectorFromString(@"SendTextMessage:");
            if ([chatVC respondsToSelector:sel]) {
                ((void (*)(id, SEL, id))objc_msgSend)(chatVC, sel, atAll);
                AAWriteLog([NSString stringWithFormat:@"== AT-ALL SENT: %@ ==\n", atAll]);
            } else {
                SEL sel2 = NSSelectorFromString(@"AsyncSendMessage:replyingMsg:referPartialInfo:isPasted:");
                if ([chatVC respondsToSelector:sel2]) {
                    ((void (*)(id, SEL, id, id, id, BOOL))objc_msgSend)(chatVC, sel2, atAll, nil, nil, NO);
                }
            }
        }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self showAtAllSuccessInChat:chatVC];
        });
    } @catch (NSException *e) {}
}


+ (void)triggerQuoteAtInChat:(id)chatVC text:(NSString *)text atNick:(NSString *)nick replyWrap:(id)replyWrap {
    if (!chatVC) return;
    @try {
        NSString *prefix = @"";
        if (nick.length && !AAGarbled(nick)) prefix = [@"@" stringByAppendingString:nick];
        NSString *finalText = @"";
        if (prefix.length) finalText = [prefix stringByAppendingString:@"\u2005"];
        if (text.length) finalText = [finalText stringByAppendingString:text];
        // Use AALastMessage (the real quoted message) and the verified AsyncSendMessage path.
        id reply = AALastMessage;
        SEL sel2 = NSSelectorFromString(@"AsyncSendMessage:replyingMsg:referPartialInfo:isPasted:");
        if ([chatVC respondsToSelector:sel2]) {
            ((void (*)(id, SEL, id, id, id, BOOL))objc_msgSend)(chatVC, sel2, finalText, reply, nil, NO);
            AAWriteLog([NSString stringWithFormat:@"== QUOTE AT SENT(async): %@ ==\n", finalText]);
        }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self showAtAllSuccessInChat:chatVC];
        });
    } @catch (NSException *e) {}
}


+ (void)sendPlainTextInChat:(id)chatVC text:(NSString *)text {
    if (!chatVC) return;
    @try {
        SEL sel = NSSelectorFromString(@"AsyncSendMessage:replyingMsg:referPartialInfo:isPasted:");
        if ([chatVC respondsToSelector:sel]) {
            ((void (*)(id, SEL, id, id, id, BOOL))objc_msgSend)(chatVC, sel, text ?: @"", nil, nil, NO);
            AAWriteLog([NSString stringWithFormat:@"== PLAIN SENT: %@ ==\n", text]);
        }
    } @catch (NSException *e) {}
}

@end
