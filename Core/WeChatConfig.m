#import "WeChatConfig.h"

static NSString * const kPrefsDomain = @"com.llld.wechatplus";

@implementation WeChatConfig

+ (NSString *)prefsDomain {
    return kPrefsDomain;
}

+ (BOOL)enabled {
    return [self boolForKey:@"enabled" defaultValue:YES];
}

+ (BOOL)boolForKey:(NSString *)key defaultValue:(BOOL)def {
    CFTypeRef value = CFPreferencesCopyAppValue((__bridge CFStringRef)key, (__bridge CFStringRef)kPrefsDomain);
    if (!value) {
        return def;
    }
    BOOL result = [(__bridge NSNumber *)value boolValue];
    CFRelease(value);
    return result;
}

+ (NSInteger)integerForKey:(NSString *)key defaultValue:(NSInteger)def {
    CFTypeRef value = CFPreferencesCopyAppValue((__bridge CFStringRef)key, (__bridge CFStringRef)kPrefsDomain);
    if (!value) {
        return def;
    }
    NSInteger result = [(__bridge NSNumber *)value integerValue];
    CFRelease(value);
    return result;
}


+ (double)doubleForKey:(NSString *)key defaultValue:(double)def {
    CFTypeRef value = CFPreferencesCopyAppValue((__bridge CFStringRef)key, (__bridge CFStringRef)kPrefsDomain);
    if (!value) {
        return def;
    }
    double result = [(__bridge NSNumber *)value doubleValue];
    CFRelease(value);
    return result;
}

+ (NSString *)stringForKey:(NSString *)key defaultValue:(NSString *)def {
    CFTypeRef value = CFPreferencesCopyAppValue((__bridge CFStringRef)key, (__bridge CFStringRef)kPrefsDomain);
    if (!value) {
        return def;
    }
    NSString *result = [NSString stringWithString:(__bridge NSString *)value];
    CFRelease(value);
    return result;
}

@end
