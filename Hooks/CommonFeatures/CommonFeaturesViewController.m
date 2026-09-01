#import "CommonFeaturesViewController.h"
#import "AnonymousAtSettingsViewController.h"

@implementation CommonFeaturesViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"常用功能";
    self.view.backgroundColor = [UIColor systemGroupedBackgroundColor];

    CGFloat w = self.view.bounds.size.width;
    CGFloat margin = 16;
    CGFloat cardW = w - margin * 2;
    CGFloat rowH = 60;

    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(margin, 120, cardW, rowH)];
    card.backgroundColor = [UIColor whiteColor];
    card.layer.cornerRadius = 12;
    card.clipsToBounds = YES;
    [self.view addSubview:card];

    // Row: 匿名艾特
    UIButton *row = [UIButton buttonWithType:UIButtonTypeSystem];
    row.frame = card.bounds;
    [row addTarget:self action:@selector(openAnonymousAt) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:row];

    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(16, 0, 200, rowH)];
    title.text = @"匿名艾特";
    title.font = [UIFont systemFontOfSize:17];
    title.textColor = [UIColor blackColor];
    [card addSubview:title];

    UILabel *arrow = [[UILabel alloc] initWithFrame:CGRectMake(cardW - 36, 0, 24, rowH)];
    arrow.text = @"\u203a";
    arrow.font = [UIFont systemFontOfSize:22];
    arrow.textColor = [UIColor lightGrayColor];
    [card addSubview:arrow];
}

- (void)openAnonymousAt {
    AnonymousAtSettingsViewController *vc = [[AnonymousAtSettingsViewController alloc] init];
    UINavigationController *nav = self.navigationController;
    if (nav) {
        [nav pushViewController:vc animated:YES];
    } else {
        [self presentViewController:vc animated:YES completion:nil];
    }
}

@end
