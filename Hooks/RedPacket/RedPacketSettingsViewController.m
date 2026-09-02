#import "RedPacketSettingsViewController.h"
#import "Core/WeChatConfig.h"
#import "RedPacketGroupPickerViewController.h"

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
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(margin, 120, cardW, rowH * 5)];
    card.backgroundColor = [UIColor whiteColor];
    card.layer.cornerRadius = 12;
    card.clipsToBounds = YES;
    [self.view addSubview:card];

    // Row 1: 总开关（自动抢红包）
    [self addRowToCard:card index:0 label:@"自动抢红包" control:({
        UISwitch *s = [[UISwitch alloc] init];
        s.on = [WeChatConfig boolForKey:@"redEnabled" defaultValue:NO];
        s.tag = 5001;
        [s addTarget:self action:@selector(enableChanged:) forControlEvents:UIControlEventValueChanged];
        s;
    })];

    // Row 2: 抢红包延迟(秒) - 自定义几秒后抢
    [self addRowToCard:card index:1 label:@"延迟几秒抢" control:({
        UITextField *f = [[UITextField alloc] initWithFrame:CGRectMake(0, 0, 120, 34)];
        f.text = [NSString stringWithFormat:@"%.1f", [WeChatConfig doubleForKey:@"redDelay" defaultValue:1.0]];
        f.placeholder = @"1.0";
        f.textAlignment = NSTextAlignmentRight;
        f.borderStyle = UITextBorderStyleNone;
        f.font = [UIFont systemFontOfSize:16];
        f.textColor = [UIColor grayColor];
        f.keyboardType = UIKeyboardTypeDecimalPad;
        f.tag = 5002;
        f;
    })];

    // Row 3: 指定群聊模式（开启后到各群聊设置页开关）
    [self addRowToCard:card index:2 label:@"指定群聊" control:({
        UISwitch *s = [[UISwitch alloc] init];
        s.on = [WeChatConfig boolForKey:@"redGroupMode" defaultValue:NO];
        s.tag = 5003;
        [s addTarget:self action:@selector(groupModeChanged:) forControlEvents:UIControlEventValueChanged];
        s;
    })];

    // Row 4: 自己发的也抢
    [self addRowToCard:card index:3 label:@"自己发的也抢" control:({
        UISwitch *s = [[UISwitch alloc] init];
        s.on = [WeChatConfig boolForKey:@"redGrabOwn" defaultValue:NO];
        s.tag = 5004;
        [s addTarget:self action:@selector(grabOwnChanged:) forControlEvents:UIControlEventValueChanged];
        s;
    })];

    // Row 5: 选择要抢的群 -> picker
    [self addRowToCard:card index:4 label:@"选择要抢的群" control:({
        UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 120, 30)];
        l.font = [UIFont systemFontOfSize:15];
        l.textColor = [UIColor grayColor];
        l.textAlignment = NSTextAlignmentRight;
        l.text = @"去选择";
        l;
    })];
    UIButton *pickBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    pickBtn.frame = CGRectMake(0, 4 * 50, card.frame.size.width, 50);
    [pickBtn addTarget:self action:@selector(openPicker) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:pickBtn];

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
    UILabel *hint = [[UILabel alloc] initWithFrame:CGRectMake(margin + 4, (save.frame.origin.y + save.frame.size.height) + 14, cardW - 8, 120)];
    hint.text = @"自动抢红包有封号风险，请谨慎使用。指定群聊：开启后到对应群聊的聊天信息页，开启自动抢红包开关，只抢开启的群。延迟几秒抢建议0.5-2秒模拟人手速。使用前需先手动点开一个红包初始化一次。";
    hint.font = [UIFont systemFontOfSize:12];
    hint.textColor = [UIColor grayColor];
    hint.numberOfLines = 6;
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

    if (index < 4) {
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

- (void)groupModeChanged:(UISwitch *)sender {
    NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName:kPrefsDomain];
    [d setBool:sender.on forKey:@"redGroupMode"];
    [d synchronize];
}

- (void)saveTapped {
    UITextField *delayField = [self.view viewWithTag:5002];
    double delay = delayField.text.doubleValue;
    if (delay < 0.1) delay = 1.0;
    NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName:kPrefsDomain];
    [d setDouble:delay forKey:@"redDelay"];
    [d synchronize];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"已保存" message:@"设置已生效" preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}


- (void)openPicker {
    RedPacketGroupPickerViewController *vc = [[RedPacketGroupPickerViewController alloc] init];
    UINavigationController *nav = self.navigationController;
    if (nav) {
        [nav pushViewController:vc animated:YES];
    } else {
        [self presentViewController:vc animated:YES completion:nil];
    }
}


- (void)grabOwnChanged:(UISwitch *)sender {
    NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName:kPrefsDomain];
    [d setBool:sender.on forKey:@"redGrabOwn"];
    [d synchronize];
}

@end
