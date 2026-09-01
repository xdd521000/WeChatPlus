#import <Foundation/Foundation.h>

@interface WeChatConfig : NSObject

// Global preference domain (shared with Preferences.app via CFPreferences)
+ (NSString *)prefsDomain;

// Master switch
+ (BOOL)enabled;

// Generic getters (values are read live, no stale cache)
+ (BOOL)boolForKey:(NSString *)key defaultValue:(BOOL)def;
+ (NSInteger)integerForKey:(NSString *)key defaultValue:(NSInteger)def;
+ (double)doubleForKey:(NSString *)key defaultValue:(double)def;
+ (NSString *)stringForKey:(NSString *)key defaultValue:(NSString *)def;

@end
