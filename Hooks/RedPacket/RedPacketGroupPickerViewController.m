#import "RedPacketGroupPickerViewController.h"
#import "RedPacketHooks.h"
#import <objc/runtime.h>

@implementation RedPacketGroupPickerViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"选择要抢的群";
    self.view.backgroundColor = [UIColor systemGroupedBackgroundColor];

    CGFloat w = self.view.bounds.size.width;
    CGFloat margin = 16;
    CGFloat rowH = 50;

    NSArray *groups = [RedPacketHooks allGroups];
    CGFloat listH = groups.count * rowH;
    if (listH == 0) listH = rowH;

    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 100, w, self.view.bounds.size.height - 160)];
    scroll.contentSize = CGSizeMake(w, listH + 80);
    [self.view addSubview:scroll];

    if (groups.count == 0) {
        UILabel *empty = [[UILabel alloc] initWithFrame:CGRectMake(margin, 20, w - margin*2, 80)];
        empty.text = @"暂时读不到群列表，请稍后重试。";
        empty.font = [UIFont systemFontOfSize:15];
        empty.textColor = [UIColor grayColor];
        empty.textAlignment = NSTextAlignmentCenter;
        empty.numberOfLines = 3;
        [scroll addSubview:empty];
        return;
    }

    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(margin, 16, w - margin*2, listH)];
    card.backgroundColor = [UIColor whiteColor];
    card.layer.cornerRadius = 12;
    card.clipsToBounds = YES;
    [scroll addSubview:card];

    for (NSUInteger i = 0; i < groups.count; i++) {
        NSString *gid = groups[i];
        NSString *name = [RedPacketHooks groupNameForGid:gid];
        if ([name isEqualToString:gid] || name.length == 0) name = gid;

        CGFloat y = i * rowH;
        UIView *row = [[UIView alloc] initWithFrame:CGRectMake(0, y, w - margin*2, rowH)];
        UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(16, 0, w - margin*2 - 110, rowH)];
        label.text = name;
        label.font = [UIFont systemFontOfSize:15];
        label.textColor = [UIColor blackColor];
        label.lineBreakMode = NSLineBreakByTruncatingTail;
        [row addSubview:label];

        UISwitch *sw = [[UISwitch alloc] init];
        sw.on = [RedPacketHooks groupEnabledForGid:gid];
        CGFloat swX = (w - margin*2) - sw.frame.size.width - 16;
        sw.frame = CGRectMake(swX, (rowH - sw.frame.size.height)/2, sw.frame.size.width, sw.frame.size.height);
        sw.tag = 9000 + i;
        [sw addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
        objc_setAssociatedObject(sw, "gidKey", gid, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [row addSubview:sw];
        [card addSubview:row];

        if (i < groups.count - 1) {
            UIView *sep = [[UIView alloc] initWithFrame:CGRectMake(16, y + rowH - 0.5, (w - margin*2) - 16, 0.5)];
            sep.backgroundColor = [UIColor colorWithWhite:0.85 alpha:1];
            [card addSubview:sep];
        }
    }

    UILabel *hint = [[UILabel alloc] initWithFrame:CGRectMake(margin, listH + 24, w - margin*2, 40)];
    hint.text = @"开启的群会参与自动抢红包；没开过的群请先打开群聊一次（自动记录）";
    hint.font = [UIFont systemFontOfSize:12];
    hint.textColor = [UIColor grayColor];
    hint.numberOfLines = 2;
    [scroll addSubview:hint];
}

- (void)switchChanged:(UISwitch *)sender {
    NSString *gid = objc_getAssociatedObject(sender, "gidKey");
    if (gid.length) {
        [RedPacketHooks setGroupEnabled:sender.on forGid:gid];
    }
}

@end
