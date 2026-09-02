#import "WeChatPlusSettingsViewController.h"
#import "Core/WeChatConfig.h"

static NSString * const kPrefsDomain = @"com.llld.wechatplus";

@implementation WeChatPlusSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"拍一拍";
    self.view.backgroundColor = [UIColor systemGroupedBackgroundColor];

    CGFloat w = self.view.bounds.size.width;
    CGFloat margin = 16;
    CGFloat cardW = w - margin * 2;
    CGFloat rowH = 50;

    // --- Card 1: group settings ---
    UIView *cardA = [[UIView alloc] initWithFrame:CGRectMake(margin, 120, cardW, rowH * 4)];
    cardA.backgroundColor = [UIColor whiteColor];
    cardA.layer.cornerRadius = 12;
    cardA.clipsToBounds = YES;
    [self.view addSubview:cardA];

    [self addRowToCard:cardA index:0 label:@"总开关" separator:YES control:({
        UISwitch *s = [[UISwitch alloc] init];
        s.on = [WeChatConfig boolForKey:@"patAllEnabled" defaultValue:YES];
        s.tag = 2001;
        [s addTarget:self action:@selector(enableChanged:) forControlEvents:UIControlEventValueChanged];
        s;
    })];

    [self addRowToCard:cardA index:1 label:@"触发关键词" separator:YES control:({
        UITextField *f = [self textFieldWithText:[WeChatConfig stringForKey:@"patCommand" defaultValue:@"拍拍全部"]
                                     placeholder:@"拍拍全部" tag:2002 keyboard:UIKeyboardTypeDefault];
        f;
    })];

    [self addRowToCard:cardA index:2 label:@"群拍间隔(秒)" separator:YES control:({
        UITextField *f = [self textFieldWithText:[NSString stringWithFormat:@"%.2f", [WeChatConfig doubleForKey:@"patInterval" defaultValue:0.5]]
                                     placeholder:@"0.5" tag:2003 keyboard:UIKeyboardTypeDecimalPad];
        f;
    })];

    [self addRowToCard:cardA index:3 label:@"人数上限" separator:NO control:({
        UITextField *f = [self textFieldWithText:[NSString stringWithFormat:@"%ld", (long)[WeChatConfig integerForKey:@"patMaxCount" defaultValue:30]]
                                     placeholder:@"30" tag:2004 keyboard:UIKeyboardTypeNumberPad];
        f;
    })];

    // --- Save button ---

    UIButton *save = [UIButton buttonWithType:UIButtonTypeSystem];
    save.frame = CGRectMake(margin, 120 + rowH * 4 + 24, cardW, 48);
    [save setTitle:@"保存" forState:UIControlStateNormal];
    save.backgroundColor = [UIColor systemBlueColor];
    [save setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    save.titleLabel.font = [UIFont boldSystemFontOfSize:17];
    save.layer.cornerRadius = 12;
    [save addTarget:self action:@selector(saveTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:save];

    // --- Hint ---
    UILabel *hint = [[UILabel alloc] initWithFrame:CGRectMake(margin + 4, (save.frame.origin.y + save.frame.size.height) + 12, cardW - 8, 110)];
    hint.text = @"群聊发「触发关键词」即可拍群里每个人（自动跳过自己）";
    hint.font = [UIFont systemFontOfSize:12];
    hint.textColor = [UIColor grayColor];
    hint.numberOfLines = 6;
    [self.view addSubview:hint];
}

- (UITextField *)textFieldWithText:(NSString *)text placeholder:(NSString *)placeholder tag:(NSInteger)tag keyboard:(UIKeyboardType)kb {
    UITextField *f = [[UITextField alloc] initWithFrame:CGRectMake(0, 0, 150, 34)];
    f.text = text;
    f.placeholder = placeholder;
    f.textAlignment = NSTextAlignmentRight;
    f.borderStyle = UITextBorderStyleNone;
    f.font = [UIFont systemFontOfSize:16];
    f.textColor = [UIColor grayColor];
    f.keyboardType = kb;
    f.tag = tag;
    return f;
}

- (void)addRowToCard:(UIView *)card index:(NSInteger)index label:(NSString *)label separator:(BOOL)sep control:(UIView *)control {
    CGFloat rowH = 50;
    CGFloat y = index * rowH;
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(16, y, 150, rowH)];
    l.text = label;
    l.font = [UIFont systemFontOfSize:16];
    l.textColor = [UIColor blackColor];
    [card addSubview:l];

    CGFloat w = card.frame.size.width;
    control.frame = CGRectMake(w - control.frame.size.width - 16, y + (rowH - control.frame.size.height) / 2, control.frame.size.width, control.frame.size.height);
    [card addSubview:control];

    if (sep) {
        UIView *sp = [[UIView alloc] initWithFrame:CGRectMake(16, y + rowH - 0.5, w - 16, 0.5)];
        sp.backgroundColor = [UIColor colorWithWhite:0.85 alpha:1];
        [card addSubview:sp];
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
    UITextField *groupIntervalField = [self.view viewWithTag:2003];
    double groupInterval = groupIntervalField.text.doubleValue;
    if (groupInterval <= 0) groupInterval = 0.5;
    UITextField *maxField = [self.view viewWithTag:2004];
    NSInteger maxCount = maxField.text.integerValue;
    if (maxCount <= 0) maxCount = 30;
    NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName:kPrefsDomain];
    [d setObject:cmd forKey:@"patCommand"];
    [d setDouble:groupInterval forKey:@"patInterval"];
    [d setInteger:maxCount forKey:@"patMaxCount"];
    [d synchronize];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"已保存" message:@"设置已生效" preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end