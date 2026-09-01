#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <UIKit/UIKit.h>
#import "Core/WeChatConfig.h"
#import "Hooks/GroupPat/GroupPatHooks.h"
#import "Hooks/SpiderMan/SpiderManHooks.h"
#import "WCPluginsAdapter/WCPluginsAdapter.h"

static void (*origPatInit)(id, SEL);
static void newPatInit(id self, SEL _cmd) {
    if (origPatInit) origPatInit(self, _cmd);
    [GroupPatHooks setPatMgr:self];
}

static void (*origContactInit)(id, SEL);
static void newContactInit(id self, SEL _cmd) {
    if (origContactInit) origContactInit(self, _cmd);
    [GroupPatHooks setContactMgr:self];
}


// Text message sending entry. If the content is our trigger command, swallow it
// and pat everyone in the group instead.
static void (*origAddMsg)(id, SEL, id, id);
static void newAddMsg(id self, SEL _cmd, id arg1, id msgWrap) {
    [SpiderManHooks registerIncoming:msgWrap];
    NSString *content = nil;
    @try { content = [msgWrap valueForKey:@"m_nsContent"]; } @catch (NSException *e) {}
    if ([WeChatConfig boolForKey:@"patAllEnabled" defaultValue:YES] && content.length > 0) {
        NSString *cmd = [WeChatConfig stringForKey:@"patCommand" defaultValue:@"拍拍全部"];
        BOOL isCmd = (cmd.length > 0 && [content isEqualToString:cmd]) ||
                     [content isEqualToString:@"拍一拍全部"] ||
                     [content isEqualToString:@"/patall"];
        if (isCmd) {
            NSString *roomID = nil;
            @try { roomID = [msgWrap valueForKey:@"m_nsToUsr"]; } @catch (NSException *e) {}
            if (roomID.length > 0 && [roomID hasSuffix:@"@chatroom"]) {
                [GroupPatHooks patAllInRoom:roomID];
                return; // swallow the command text
            }
        }
    }
    if (origAddMsg) origAddMsg(self, _cmd, arg1, msgWrap);
}


// Register this plugin into wcplugins (WeChat plugin organizer).


static void registerToWCPlugins(void) {
    [WCPluginsAdapter registerToWCPlugins];
}

static void scheduleRegister(void) {
    for (int i = 1; i <= 15; i++) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, i * NSEC_PER_SEC),
                       dispatch_get_main_queue(), ^{ registerToWCPlugins(); });
    }
}

static void swizzleInstance(Class cls, SEL sel, IMP newImp, IMP *origOut) {
    if (!cls || !sel || !newImp || !origOut) return;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;
    *origOut = method_getImplementation(m);
    method_setImplementation(m, newImp);
}

static void tryInstall(void) {
    Class pm = NSClassFromString(@"SendPatMgr");
    if (pm && !origPatInit) {
        swizzleInstance(pm, NSSelectorFromString(@"onServiceInit"), (IMP)newPatInit, (IMP *)&origPatInit);
    }
    Class cm = NSClassFromString(@"CContactMgr");
    if (cm && !origContactInit) {
        swizzleInstance(cm, NSSelectorFromString(@"onServiceInit"), (IMP)newContactInit, (IMP *)&origContactInit);
    }

    Class cmMsg = NSClassFromString(@"CMessageMgr");
    if (cmMsg && !origAddMsg) {
        swizzleInstance(cmMsg, NSSelectorFromString(@"AddMsg:MsgWrap:"), (IMP)newAddMsg, (IMP *)&origAddMsg);
    }

    [SpiderManHooks installHooks];
}

__attribute__((constructor))
static void WeChatPlusInit(void) {
    tryInstall();
    registerToWCPlugins();
    scheduleRegister();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 500 * NSEC_PER_MSEC),
                   dispatch_get_global_queue(0, 0), ^{ tryInstall(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1500 * NSEC_PER_MSEC),
                   dispatch_get_global_queue(0, 0), ^{ tryInstall(); });
}
