#import "WeChatPlusSettingsViewController.h"
#import "Core/WeChatConfig.h"

static NSString * const kPrefsDomain = @"com.llld.wechatplus";

@implementation WeChatPlusSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"小叮当拍一拍全部";
    self.view.backgroundColor = [UIColor whiteColor];

    CGFloat w = self.view.bounds.size.width;

    UILabel *enableLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 110, 160, 34)];
    enableLabel.text = @"总开关";
    enableLabel.font = [UIFont systemFontOfSize:17];
    [self.view addSubview:enableLabel];
    UISwitch *enableSwitch = [[UISwitch alloc] initWithFrame:CGRectMake(w - 70, 112, 51, 31)];
    enableSwitch.on = [WeChatConfig boolForKey:@"patAllEnabled" defaultValue:YES];
    enableSwitch.tag = 2001;
    [enableSwitch addTarget:self action:@selector(enableChanged:) forControlEvents:UIControlEventValueChanged];
    [self.view addSubview:enableSwitch];

    UILabel *cmdLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 170, 160, 34)];
    cmdLabel.text = @"触发关键词";
    cmdLabel.font = [UIFont systemFontOfSize:17];
    [self.view addSubview:cmdLabel];
    UITextField *cmdField = [[UITextField alloc] initWithFrame:CGRectMake(w - 210, 168, 190, 36)];
    cmdField.text = [WeChatConfig stringForKey:@"patCommand" defaultValue:@"拍拍全部"];
    cmdField.placeholder = @"拍拍全部";
    cmdField.textAlignment = NSTextAlignmentRight;
    cmdField.borderStyle = UITextBorderStyleRoundedRect;
    cmdField.font = [UIFont systemFontOfSize:15];
    cmdField.tag = 2002;
    [self.view addSubview:cmdField];

    UILabel *intervalLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 224, 170, 34)];
    intervalLabel.text = @"拍一拍间隔(秒)";
    intervalLabel.font = [UIFont systemFontOfSize:17];
    [self.view addSubview:intervalLabel];
    UITextField *intervalField = [[UITextField alloc] initWithFrame:CGRectMake(w - 210, 222, 190, 36)];
    intervalField.text = [NSString stringWithFormat:@"%.2f", [WeChatConfig doubleForKey:@"patInterval" defaultValue:0.5]];
    intervalField.placeholder = @"0.5";
    intervalField.textAlignment = NSTextAlignmentRight;
    intervalField.borderStyle = UITextBorderStyleRoundedRect;
    intervalField.font = [UIFont systemFontOfSize:15];
    intervalField.keyboardType = UIKeyboardTypeDecimalPad;
    intervalField.tag = 2003;
    [self.view addSubview:intervalField];

    UILabel *maxLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 278, 170, 34)];
    maxLabel.text = @"人数上限";
    maxLabel.font = [UIFont systemFontOfSize:17];
    [self.view addSubview:maxLabel];
    UITextField *maxField = [[UITextField alloc] initWithFrame:CGRectMake(w - 210, 276, 190, 36)];
    maxField.text = [NSString stringWithFormat:@"%ld", (long)[WeChatConfig integerForKey:@"patMaxCount" defaultValue:30]];
    maxField.placeholder = @"30";
    maxField.textAlignment = NSTextAlignmentRight;
    maxField.borderStyle = UITextBorderStyleRoundedRect;
    maxField.font = [UIFont systemFontOfSize:15];
    maxField.keyboardType = UIKeyboardTypeNumberPad;
    maxField.tag = 2004;
    [self.view addSubview:maxField];

    UILabel *hint = [[UILabel alloc] initWithFrame:CGRectMake(20, 334, w - 40, 66)];
    hint.text = @"在群聊输入框输入关键词并发送，自动对群成员逐个拍一拍（跳过自己）。\n大群 + 间隔太小可能有风险，如果闪退就调大间隔或减人数。";
    hint.font = [UIFont systemFontOfSize:12];
    hint.textColor = [UIColor grayColor];
    hint.numberOfLines = 3;
    [self.view addSubview:hint];

    UIButton *save = [UIButton buttonWithType:UIButtonTypeSystem];
    save.frame = CGRectMake(20, 404, w - 40, 44);
    [save setTitle:@"保存" forState:UIControlStateNormal];
    save.backgroundColor = [UIColor systemBlueColor];
    [save setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    save.layer.cornerRadius = 10;
    [save addTarget:self action:@selector(saveTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:save];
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
