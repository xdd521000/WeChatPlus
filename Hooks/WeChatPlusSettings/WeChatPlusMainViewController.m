#import "WeChatPlusMainViewController.h"
#import "WeChatPlusSettingsViewController.h"

@implementation WeChatPlusMainViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"小叮当";
    self.view.backgroundColor = [UIColor systemGroupedBackgroundColor];

    CGFloat w = self.view.bounds.size.width;
    CGFloat margin = 16;
    CGFloat cardW = w - margin * 2;
    CGFloat rowH = 60;
    CGFloat y = 150;

    // Feature list card
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(margin, y, cardW, rowH)];
    card.backgroundColor = [UIColor whiteColor];
    card.layer.cornerRadius = 12;
    card.clipsToBounds = YES;
    [self.view addSubview:card];

    // Row: 拍一拍 -> settings subpage
    UIButton *patRow = [UIButton buttonWithType:UIButtonTypeSystem];
    patRow.frame = card.bounds;
    [patRow addTarget:self action:@selector(openPatSettings) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:patRow];

    UILabel *patTitle = [[UILabel alloc] initWithFrame:CGRectMake(16, 0, 180, rowH)];
    patTitle.text = @"拍一拍";
    patTitle.font = [UIFont systemFontOfSize:17];
    patTitle.textColor = [UIColor blackColor];
    [card addSubview:patTitle];

    UILabel *patArrow = [[UILabel alloc] initWithFrame:CGRectMake(cardW - 36, 0, 24, rowH)];
    patArrow.text = @"\u203a";
    patArrow.font = [UIFont systemFontOfSize:22];
    patArrow.textColor = [UIColor lightGrayColor];
    [card addSubview:patArrow];

    // Version at bottom
    UILabel *ver = [[UILabel alloc] initWithFrame:CGRectMake(0, self.view.bounds.size.height - 70, w, 24)];
    ver.text = @"版本 0.5.0";
    ver.textAlignment = NSTextAlignmentCenter;
    ver.font = [UIFont systemFontOfSize:12];
    ver.textColor = [UIColor grayColor];
    [self.view addSubview:ver];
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
