#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

@interface GroupPatHooks : NSObject

+ (void)setPatMgr:(id)mgr;
+ (void)setContactMgr:(id)mgr;

// Bulk-pat flag: while YES, WeChat's trait-collection override is skipped to
// avoid the UIWindow assertion when many pats are sent in a row.
+ (BOOL)isBulkPatting;
+ (void)setBulkPatting:(BOOL)value;

// Pat all members of the given group (skips self, with delay).
+ (void)patAllInRoom:(NSString *)roomID;

@end
