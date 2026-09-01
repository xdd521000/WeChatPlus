#import "WeChatPlusMainViewController.h"
#import "WeChatPlusSettingsViewController.h"

@implementation WeChatPlusMainViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"小叮当拍一拍全部";
    self.view.backgroundColor = [UIColor systemGroupedBackgroundColor];

    CGFloat w = self.view.bounds.size.width;
    CGFloat margin = 16;
    CGFloat cardW = w - margin * 2;

    // Feature list card
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(margin, 120, cardW, 60)];
    card.backgroundColor = [UIColor whiteColor];
    card.layer.cornerRadius = 12;
    card.clipsToBounds = YES;
    [self.view addSubview:card];

    // "拍一拍" row (tap -> settings subpage)
    UIButton *patRow = [UIButton buttonWithType:UIButtonTypeSystem];
    patRow.frame = card.bounds;
    [patRow addTarget:self action:@selector(openPatSettings) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:patRow];

    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(16, 0, 160, 60)];
    title.text = @"拍一拍";
    title.font = [UIFont systemFontOfSize:17];
    title.textColor = [UIColor blackColor];
    [card addSubview:title];

    UILabel *arrow = [[UILabel alloc] initWithFrame:CGRectMake(cardW - 36, 0, 24, 60)];
    arrow.text = @"›";
    arrow.font = [UIFont systemFontOfSize:22];
    arrow.textColor = [UIColor lightGrayColor];
    [card addSubview:arrow];
}

- (void)openPatSettings {
    WeChatPlusSettingsViewController *vc = [[WeChatPlusSettingsViewController alloc] init];
    UINavigationController *nav = self.navigationController;
    if (nav) {
        [nav pushViewController:vc animated:YES];
    } else {
        [self presentViewController:vc animated:YES completion:nil];
    }
}

@end
