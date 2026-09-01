#import <UIKit/UIKit.h>
#import <objc/runtime.h>

@interface PSListController : UIViewController {
    NSArray *_specifiers;
}
- (id)loadSpecifiersFromPlistName:(NSString *)name target:(id)target;
@end

@implementation PSListController
@end

@interface WeChatPlusPrefsListController : PSListController
@end

@implementation WeChatPlusPrefsListController
- (id)specifiers {
    if (_specifiers == nil) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}
@end
