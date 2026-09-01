#import "RedPacketSettingsViewController.h"
#import "Core/WeChatConfig.h"
#import "RedPacketHooks.h"

static NSString * const kPrefsDomain = @"com.llld.wechatplus";

@implementation RedPacketSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"红包";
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
        s.on = [WeChatConfig boolForKey:@"redEnabled" defaultValue:NO];
        s.tag = 5001;
        [s addTarget:self action:@selector(enableChanged:) forControlEvents:UIControlEventValueChanged];
        s;
    })];

    // Row 2: 抢红包延迟(秒)
    [self addRowToCard:card index:1 label:@"抢红包延迟(秒)" control:({
        UITextField *f = [[UITextField alloc] initWithFrame:CGRectMake(0, 0, 120, 34)];
        f.text = [NSString stringWithFormat:@"%.2f", [WeChatConfig doubleForKey:@"redDelay" defaultValue:0.5]];
        f.placeholder = @"0.5";
        f.textAlignment = NSTextAlignmentRight;
        f.borderStyle = UITextBorderStyleNone;
        f.font = [UIFont systemFontOfSize:16];
        f.textColor = [UIColor grayColor];
        f.keyboardType = UIKeyboardTypeDecimalPad;
        f.tag = 5002;
        f;
    })];

    // Row 3: 自动开红包
    [self addRowToCard:card index:2 label:@"自动开红包" control:({
        UISwitch *s = [[UISwitch alloc] init];
        s.on = [WeChatConfig boolForKey:@"redAutoOpen" defaultValue:YES];
        s.tag = 5003;
        [s addTarget:self action:@selector(autoOpenChanged:) forControlEvents:UIControlEventValueChanged];
        s;
    })];

    // Row 4: 模块状态
    [self addRowToCard:card index:3 label:@"红包模块" control:({
        UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 140, 30)];
        l.font = [UIFont systemFontOfSize:15];
        l.textColor = [UIColor grayColor];
        l.textAlignment = NSTextAlignmentRight;
        l.text = [RedPacketHooks moduleReady] ? @"已找到" : @"未找到";
        l;
    })];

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
    hint.text = @"自动抢红包属于微信自动化操作，有封号风险，请谨慎使用\n延迟建议 0.3-1.0 秒，模拟人手速降低风控\n红包模块状态显示「未找到」表示当前微信版本接口需适配";
    hint.font = [UIFont systemFontOfSize:12];
    hint.textColor = [UIColor grayColor];
    hint.numberOfLines = 4;
    [self.view addSubview:hint];

    // Version
    UILabel *ver = [[UILabel alloc] initWithFrame:CGRectMake(0, self.view.bounds.size.height - 70, w, 24)];
    ver.text = @"版本 0.4.0";
    ver.textAlignment = NSTextAlignmentCenter;
    ver.font = [UIFont systemFontOfSize:12];
    ver.textColor = [UIColor grayColor];
    [self.view addSubview:ver];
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
    [d setBool:sender.on forKey:@"redEnabled"];
    [d synchronize];
}

- (void)autoOpenChanged:(UISwitch *)sender {
    NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName:kPrefsDomain];
    [d setBool:sender.on forKey:@"redAutoOpen"];
    [d synchronize];
}

- (void)saveTapped {
    UITextField *delayField = [self.view viewWithTag:5002];
    double delay = delayField.text.doubleValue;
    if (delay < 0.05) delay = 0.5;
    NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName:kPrefsDomain];
    [d setDouble:delay forKey:@"redDelay"];
    [d synchronize];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"已保存" message:@"设置已生效" preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
