#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

@interface GroupPatHooks : NSObject

+ (void)setPatMgr:(id)mgr;
+ (void)setContactMgr:(id)mgr;

// Pat every member of the given group (skips self, with delay).
+ (void)patAllInRoom:(NSString *)roomID;
+ (NSString *)selfUsername;
+ (BOOL)sendPatToUsername:(NSString *)username inRoom:(NSString *)roomID fromUser:(NSString *)fromUser scene:(unsigned long long)scene;
+ (BOOL)sendPatToUsername:(NSString *)username inRoom:(NSString *)roomID fromUser:(NSString *)fromUser;



@end