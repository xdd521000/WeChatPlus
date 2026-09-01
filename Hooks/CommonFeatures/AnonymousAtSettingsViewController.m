#import "AnonymousAtSettingsViewController.h"
#import "Core/WeChatConfig.h"

static NSString * const kPrefsDomain = @"com.llld.wechatplus";

@implementation AnonymousAtSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"匿名艾特";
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
        s.on = [WeChatConfig boolForKey:@"atAnonymousEnabled" defaultValue:NO];
        s.tag = 6001;
        [s addTarget:self action:@selector(enableChanged:) forControlEvents:UIControlEventValueChanged];
        s;
    })];

    // Row 2: 触发关键词
    [self addRowToCard:card index:1 label:@"自定义关键词" control:({
        UITextField *f = [[UITextField alloc] initWithFrame:CGRectMake(0, 0, 180, 34)];
        f.text = [WeChatConfig stringForKey:@"atAnonymousCommand" defaultValue:@"匿名艾特"];
        f.placeholder = @"匿名艾特";
        f.textAlignment = NSTextAlignmentRight;
        f.borderStyle = UITextBorderStyleNone;
        f.font = [UIFont systemFontOfSize:16];
        f.textColor = [UIColor grayColor];
        f.tag = 6002;
        [f addTarget:self action:@selector(commandChanged:) forControlEvents:UIControlEventEditingChanged];
        f;
    })];

    // Row 3: 艾特范围
    [self addRowToCard:card index:2 label:@"艾特范围" control:({
        UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 140, 30)];
        l.font = [UIFont systemFontOfSize:15];
        l.textColor = [UIColor grayColor];
        l.textAlignment = NSTextAlignmentRight;
        l.text = @"所有人";
        l;
    })];

    // Row 4: @全体成功提示
    [self addRowToCard:card index:3 label:@"@全体成功提示" control:({
        UISwitch *s2 = [[UISwitch alloc] init];
        s2.on = [WeChatConfig boolForKey:@"atAllSuccessTip" defaultValue:YES];
        s2.tag = 6003;
        [s2 addTarget:self action:@selector(tipChanged:) forControlEvents:UIControlEventValueChanged];
        s2;
    })];

    // Save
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
    hint.text = @"在群聊输入触发关键词发送，自动@所有人（普通成员也可用）\n@所有人功能受微信权限限制，群主/管理员不受影响\n非人工操作有风控风险，请谨慎使用";
    hint.font = [UIFont systemFontOfSize:12];
    hint.textColor = [UIColor grayColor];
    hint.numberOfLines = 4;
    [self.view addSubview:hint];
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

    if (index < 2) {
        UIView *sep = [[UIView alloc] initWithFrame:CGRectMake(16, y + rowH - 0.5, w - 16, 0.5)];
        sep.backgroundColor = [UIColor colorWithWhite:0.85 alpha:1];
        [card addSubview:sep];
    }
}

- (void)enableChanged:(UISwitch *)sender {
    NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName:kPrefsDomain];
    [d setBool:sender.on forKey:@"atAnonymousEnabled"];
    [d synchronize];
}

- (void)saveTapped {
    UITextField *cmdField = [self.view viewWithTag:6002];
    NSString *cmd = cmdField.text.length ? cmdField.text : @"匿名艾特";
    NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName:kPrefsDomain];
    [d setObject:cmd forKey:@"atAnonymousCommand"];
    [d synchronize];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"已保存" message:@"设置已生效" preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}


- (void)commandChanged:(UITextField *)sender {
    NSString *cmd = sender.text.length ? sender.text : @"匿名艾特";
    NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName:kPrefsDomain];
    [d setObject:cmd forKey:@"atAnonymousCommand"];
    [d synchronize];
}


- (void)tipChanged:(UISwitch *)sender {
    NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName:kPrefsDomain];
    [d setBool:sender.on forKey:@"atAllSuccessTip"];
    [d synchronize];
}

@end
