#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

@interface AnonymousAtHooks : NSObject
+ (void)installHooks;
+ (void)registerIncoming:(id)wrap;
+ (void)triggerQuoteInChat:(id)chatVC text:(NSString *)text;
+ (void)triggerAtAllInChat:(id)chatVC text:(NSString *)text;
+ (void)triggerSmartInChat:(id)chatVC text:(NSString *)text;
+ (void)triggerQuoteAtInChat:(id)chatVC text:(NSString *)text atNick:(NSString *)nick replyWrap:(id)replyWrap;
+ (void)sendPlainTextInChat:(id)chatVC text:(NSString *)text;
+ (UIViewController *)currentChatVC;
+ (NSString *)extractTitleFromContent:(NSString *)content;
+ (NSString *)extractDisplayNameFromContent:(NSString *)content;
@end
