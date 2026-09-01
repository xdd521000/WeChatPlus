#import "WeChatPlusSettingsViewController.h"
#import "Core/WeChatConfig.h"

static NSString * const kPrefsDomain = @"com.llld.wechatplus";

@implementation WeChatPlusSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"小叮当拍一拍全部";
    self.view.backgroundColor = [UIColor systemGroupedBackgroundColor];

    CGFloat w = self.view.bounds.size.width;
    CGFloat margin = 16;

    // --- Group card: settings rows ---
    CGFloat cardW = w - margin * 2;
    CGFloat rowH = 50;
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(margin, 20, cardW, rowH * 4)];
    card.backgroundColor = [UIColor whiteColor];
    card.layer.cornerRadius = 12;
    card.clipsToBounds = YES;
    [self.view addSubview:card];

    // Row 1: 总开关
    [self addRowToCard:card index:0 label:@"总开关" control:({
        UISwitch *s = [[UISwitch alloc] init];
        s.on = [WeChatConfig boolForKey:@"patAllEnabled" defaultValue:YES];
        s.tag = 2001;
        [s addTarget:self action:@selector(enableChanged:) forControlEvents:UIControlEventValueChanged];
        s;
    })];

    // Row 2: 触发关键词
    [self addRowToCard:card index:1 label:@"触发关键词" control:({
        UITextField *f = [[UITextField alloc] initWithFrame:CGRectMake(0, 0, 180, 34)];
        f.text = [WeChatConfig stringForKey:@"patCommand" defaultValue:@"拍拍全部"];
        f.placeholder = @"拍拍全部";
        f.textAlignment = NSTextAlignmentRight;
        f.borderStyle = UITextBorderStyleNone;
        f.font = [UIFont systemFontOfSize:16];
        f.textColor = [UIColor grayColor];
        f.tag = 2002;
        f;
    })];

    // Row 3: 拍一拍间隔(秒)
    [self addRowToCard:card index:2 label:@"拍一拍间隔(秒)" control:({
        UITextField *f = [[UITextField alloc] initWithFrame:CGRectMake(0, 0, 120, 34)];
        f.text = [NSString stringWithFormat:@"%.2f", [WeChatConfig doubleForKey:@"patInterval" defaultValue:0.5]];
        f.placeholder = @"0.5";
        f.textAlignment = NSTextAlignmentRight;
        f.borderStyle = UITextBorderStyleNone;
        f.font = [UIFont systemFontOfSize:16];
        f.textColor = [UIColor grayColor];
        f.keyboardType = UIKeyboardTypeDecimalPad;
        f.tag = 2003;
        f;
    })];

    // Row 4: 人数上限
    [self addRowToCard:card index:3 label:@"人数上限" control:({
        UITextField *f = [[UITextField alloc] initWithFrame:CGRectMake(0, 0, 120, 34)];
        f.text = [NSString stringWithFormat:@"%ld", (long)[WeChatConfig integerForKey:@"patMaxCount" defaultValue:30]];
        f.placeholder = @"30";
        f.textAlignment = NSTextAlignmentRight;
        f.borderStyle = UITextBorderStyleNone;
        f.font = [UIFont systemFontOfSize:16];
        f.textColor = [UIColor grayColor];
        f.keyboardType = UIKeyboardTypeNumberPad;
        f.tag = 2004;
        f;
    })];

    // --- Save button ---
    UIButton *save = [UIButton buttonWithType:UIButtonTypeSystem];
    save.frame = CGRectMake(margin, (card.frame.origin.y + card.frame.size.height) + 24, cardW, 48);
    [save setTitle:@"保存" forState:UIControlStateNormal];
    save.backgroundColor = [UIColor systemBlueColor];
    [save setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    save.titleLabel.font = [UIFont boldSystemFontOfSize:17];
    save.layer.cornerRadius = 12;
    [save addTarget:self action:@selector(saveTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:save];

    // --- Hint ---
    UILabel *hint = [[UILabel alloc] initWithFrame:CGRectMake(margin + 4, (save.frame.origin.y + save.frame.size.height) + 14, cardW - 8, 60)];
    hint.text = @"在群聊输入框输入关键词并发送，自动对群成员逐个拍一拍（跳过自己）。\n大群 + 间隔太小可能有风险，如果闪退就调大间隔或减人数。";
    hint.font = [UIFont systemFontOfSize:12];
    hint.textColor = [UIColor grayColor];
    hint.numberOfLines = 3;
    [self.view addSubview:hint];

    // --- Version ---
    UILabel *ver = [[UILabel alloc] initWithFrame:CGRectMake(0, self.view.bounds.size.height - 70, w, 24)];
    ver.text = @"版本 0.2.0";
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
    [d setBool:sender.on forKey:@"patAllEnabled"];
    [d synchronize];
}

- (void)saveTapped {
    UITextField *cmdField = [self.view viewWithTag:2002];
    NSString *cmd = cmdField.text.length ? cmdField.text : @"拍拍全部";
    UITextField *intervalField = [self.view viewWithTag:2003];
    double interval = intervalField.text.doubleValue;
    if (interval <= 0) interval = 0.5;
    UITextField *maxField = [self.view viewWithTag:2004];
    NSInteger maxCount = maxField.text.integerValue;
    if (maxCount <= 0) maxCount = 30;
    NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName:kPrefsDomain];
    [d setObject:cmd forKey:@"patCommand"];
    [d setDouble:interval forKey:@"patInterval"];
    [d setInteger:maxCount forKey:@"patMaxCount"];
    [d synchronize];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"已保存" message:@"设置已生效" preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
