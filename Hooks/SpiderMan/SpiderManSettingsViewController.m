#import "SpiderManSettingsViewController.h"
#import "Core/WeChatConfig.h"
#import "SpiderManHooks.h"

static NSString * const kPrefsDomain = @"com.llld.wechatplus";

@implementation SpiderManSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"蜘蛛侠弹窗";
    self.view.backgroundColor = [UIColor systemGroupedBackgroundColor];

    CGFloat w = self.view.bounds.size.width;
    CGFloat margin = 16;

    CGFloat cardW = w - margin * 2;
    CGFloat rowH = 50;
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(margin, 120, cardW, rowH * 4)];
    card.backgroundColor = [UIColor whiteColor];
    card.layer.cornerRadius = 12;
    card.clipsToBounds = YES;
    [self.view addSubview:card];

    // Row 1: 总开关
    [self addRowToCard:card index:0 label:@"总开关" control:({
        UISwitch *s = [[UISwitch alloc] init];
        s.on = [WeChatConfig boolForKey:@"mjEnabled" defaultValue:NO];
        s.tag = 3001;
        [s addTarget:self action:@selector(enableChanged:) forControlEvents:UIControlEventValueChanged];
        s;
    })];

    // Row 2: 触发关键词
    [self addRowToCard:card index:1 label:@"触发关键词" control:({
        UITextField *f = [[UITextField alloc] initWithFrame:CGRectMake(0, 0, 180, 34)];
        f.text = [WeChatConfig stringForKey:@"mjCommand" defaultValue:@"mj"];
        f.placeholder = @"mj";
        f.textAlignment = NSTextAlignmentRight;
        f.borderStyle = UITextBorderStyleNone;
        f.font = [UIFont systemFontOfSize:16];
        f.textColor = [UIColor grayColor];
        f.tag = 3002;
        f;
    })];

    // Row 3: 素材状态
    UILabel *statusLabel = [self statusLabel];
    statusLabel.tag = 3003;
    [self addRowToCard:card index:2 label:@"素材状态" control:statusLabel];

    // Row 4: 素材操作（初始化 / 删除）
    UIView *ops = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 150, 30)];
    UIButton *initBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    initBtn.frame = CGRectMake(0, 0, 70, 30);
    [initBtn setTitle:@"初始化素材" forState:UIControlStateNormal];
    initBtn.titleLabel.font = [UIFont systemFontOfSize:14];
    initBtn.tag = 3004;
    [initBtn addTarget:self action:@selector(initAssetsTapped) forControlEvents:UIControlEventTouchUpInside];
    [ops addSubview:initBtn];
    UIButton *delBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    delBtn.frame = CGRectMake(76, 0, 70, 30);
    [delBtn setTitle:@"删除素材" forState:UIControlStateNormal];
    delBtn.titleLabel.font = [UIFont systemFontOfSize:14];
    [delBtn setTitleColor:[UIColor systemRedColor] forState:UIControlStateNormal];
    delBtn.tag = 3005;
    [delBtn addTarget:self action:@selector(deleteAssetsTapped) forControlEvents:UIControlEventTouchUpInside];
    [ops addSubview:delBtn];
    [self addRowToCard:card index:3 label:@"素材操作" control:ops];

    // Save button
    UIButton *save = [UIButton buttonWithType:UIButtonTypeSystem];
    save.frame = CGRectMake(margin, (card.frame.origin.y + card.frame.size.height) + 24, cardW, 48);
    [save setTitle:@"保存" forState:UIControlStateNormal];
    save.backgroundColor = [UIColor systemBlueColor];
    [save setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    save.titleLabel.font = [UIFont boldSystemFontOfSize:17];
    save.layer.cornerRadius = 12;
    [save addTarget:self action:@selector(saveTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:save];

    // Hint
    UILabel *hint = [[UILabel alloc] initWithFrame:CGRectMake(margin + 4, (save.frame.origin.y + save.frame.size.height) + 14, cardW - 8, 90)];
    hint.text = @"发送或收到触发关键词（如 mj、mjmj）即播放蜘蛛侠动画\n首次开启需先初始化素材（约 70MB，需网络下载）\n大群或频繁触发可能有风险，请酌情使用";
    hint.font = [UIFont systemFontOfSize:12];
    hint.textColor = [UIColor grayColor];
    hint.numberOfLines = 4;
    [self.view addSubview:hint];

    // Source note
    UILabel *src = [[UILabel alloc] initWithFrame:CGRectMake(margin + 4, (hint.frame.origin.y + hint.frame.size.height) + 8, cardW - 8, 20)];
    src.text = @"此功能是在github开源下载.作者未知";
    src.font = [UIFont systemFontOfSize:12];
    src.textColor = [UIColor grayColor];
    src.textAlignment = NSTextAlignmentCenter;
    [self.view addSubview:src];


}

- (UILabel *)statusLabel {
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 140, 30)];
    l.font = [UIFont systemFontOfSize:15];
    l.textColor = [UIColor grayColor];
    l.textAlignment = NSTextAlignmentRight;
    l.text = [SpiderManHooks assetsReady] ? @"已就绪" : @"未就绪";
    return l;
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    UILabel *status = [self.view viewWithTag:3003];
    if (status) status.text = [SpiderManHooks assetsReady] ? @"已就绪" : @"未就绪";
}

- (void)addRowToCard:(UIView *)card index:(NSInteger)index label:(NSString *)label control:(UIView *)control {
    CGFloat rowH = 50;
    CGFloat y = index * rowH;
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(16, y, 140, rowH)];
    l.text = label;
    l.font = [UIFont systemFontOfSize:16];
    l.textColor = [UIColor blackColor];
    [card addSubview:l];

    CGFloat w = card.frame.size.width;
    control.frame = CGRectMake(w - control.frame.size.width - 16, y + (rowH - control.frame.size.height) / 2, control.frame.size.width, control.frame.size.height);
    [card addSubview:control];

    if (index < 3) {
        UIView *sep = [[UIView alloc] initWithFrame:CGRectMake(16, y + rowH - 0.5, w - 16, 0.5)];
        sep.backgroundColor = [UIColor colorWithWhite:0.85 alpha:1];
        [card addSubview:sep];
    }
}

- (void)enableChanged:(UISwitch *)sender {
    NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName:kPrefsDomain];
    [d setBool:sender.on forKey:@"mjEnabled"];
    [d synchronize];
}

- (void)saveTapped {
    UITextField *cmdField = [self.view viewWithTag:3002];
    NSString *cmd = cmdField.text.length ? cmdField.text : @"mj";
    NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName:kPrefsDomain];
    [d setObject:cmd forKey:@"mjCommand"];
    [d synchronize];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"已保存" message:@"设置已生效" preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)initAssetsTapped {
    if ([SpiderManHooks assetsReady]) {
        [self alert:@"素材已就绪" message:@"无需重复初始化"];
        return;
    }
    [SpiderManHooks ensureAssets];
    [self alert:@"开始初始化" message:@"素材约 70MB，正在后台下载，完成前无法播放"];
}

- (void)deleteAssetsTapped {
    [SpiderManHooks deleteAssets];
    [self alert:@"已删除" message:@"本地动画素材已删除"];
}

- (void)alert:(NSString *)title message:(NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
