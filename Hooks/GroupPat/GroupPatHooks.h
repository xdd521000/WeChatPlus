#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

@interface GroupPatHooks : NSObject

+ (void)setPatMgr:(id)mgr;
+ (void)setContactMgr:(id)mgr;

// Pat every member of the given group (skips self, with delay).
+ (void)patAllInRoom:(NSString *)roomID;

// Pat one friend (private chat) repeatedly, scene=1, with small delay.
+ (void)patFriend:(NSString *)peerID times:(NSInteger)times;

@end