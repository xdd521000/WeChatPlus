#import "WeChatPlusMainViewController.h"
#import "WeChatPlusSettingsViewController.h"
#import "Hooks/SpiderMan/SpiderManSettingsViewController.h"

@implementation WeChatPlusMainViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"小叮当";
    self.view.backgroundColor = [UIColor systemGroupedBackgroundColor];

    CGFloat w = self.view.bounds.size.width;
    CGFloat margin = 16;
    CGFloat cardW = w - margin * 2;
    CGFloat rowH = 60;
    CGFloat y = 120;

    // Feature list card with two rows
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(margin, y, cardW, rowH * 2)];
    card.backgroundColor = [UIColor whiteColor];
    card.layer.cornerRadius = 12;
    card.clipsToBounds = YES;
    [self.view addSubview:card];

    // Row 1: 拍一拍 -> settings subpage
    UIButton *patRow = [UIButton buttonWithType:UIButtonTypeSystem];
    patRow.frame = CGRectMake(0, 0, cardW, rowH);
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

    UIView *sep = [[UIView alloc] initWithFrame:CGRectMake(16, rowH - 0.5, cardW - 16, 0.5)];
    sep.backgroundColor = [UIColor colorWithWhite:0.85 alpha:1];
    [card addSubview:sep];

    // Row 2: 蜘蛛侠弹窗 -> settings subpage
    UIButton *spiderRow = [UIButton buttonWithType:UIButtonTypeSystem];
    spiderRow.frame = CGRectMake(0, rowH, cardW, rowH);
    [spiderRow addTarget:self action:@selector(openSpiderManSettings) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:spiderRow];

    UILabel *spiderTitle = [[UILabel alloc] initWithFrame:CGRectMake(16, rowH, 180, rowH)];
    spiderTitle.text = @"蜘蛛侠弹窗";
    spiderTitle.font = [UIFont systemFontOfSize:17];
    spiderTitle.textColor = [UIColor blackColor];
    [card addSubview:spiderTitle];

    UILabel *spiderArrow = [[UILabel alloc] initWithFrame:CGRectMake(cardW - 36, rowH, 24, rowH)];
    spiderArrow.text = @"\u203a";
    spiderArrow.font = [UIFont systemFontOfSize:22];
    spiderArrow.textColor = [UIColor lightGrayColor];
    [card addSubview:spiderArrow];

    // Version at bottom of the entry page
    UILabel *ver = [[UILabel alloc] initWithFrame:CGRectMake(0, self.view.bounds.size.height - 70, w, 24)];
    ver.text = @"版本 0.4.0";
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

- (void)openSpiderManSettings {
    SpiderManSettingsViewController *vc = [[SpiderManSettingsViewController alloc] init];
    UINavigationController *nav = self.navigationController;
    if (nav) {
        [nav pushViewController:vc animated:YES];
    } else {
        [self presentViewController:vc animated:YES completion:nil];
    }
}





@end
