#import "ChatViewController.h"
#import <QuartzCore/QuartzCore.h>
#import "APIClient.h"
#import "SettingsViewController.h"
#import "ModelListViewController.h"

static NSString *const kHistoryKey = @"history";
static NSString *const kProviderKey = @"provider";

@interface ChatViewController ()
@property (strong, nonatomic) UITableView *table;
@property (strong, nonatomic) UIView *inputBar;
@property (strong, nonatomic) UITextField *field;
@property (strong, nonatomic) UIButton *sendButton;
@property (strong, nonatomic) UIButton *modelButton;
@property (assign, nonatomic) NSInteger providerIndex;
@property (strong, nonatomic) NSArray *providerNames;
@property (strong, nonatomic) NSMutableArray *messages;
@property (strong, nonatomic) NSArray *providers;
@property (assign, nonatomic) BOOL busy;
@property (assign, nonatomic) CGFloat keyboardHeight;
@property (assign, nonatomic) BOOL askedSettings;
@end

@implementation ChatViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithWhite:0.9 alpha:1];
    self.providers = @[@"claude", @"nemotron", @"gemini", @"openrouter"];

    NSArray *saved = [[NSUserDefaults standardUserDefaults] arrayForKey:kHistoryKey];
    self.messages = saved ? [saved mutableCopy] : [NSMutableArray array];

    // Выбор модели: одна кнопка, по нажатию выезжает список
    self.providerNames = @[@"Claude", @"Nemotron", @"Gemini", @"OpenRouter"];
    NSInteger savedProvider = [[NSUserDefaults standardUserDefaults] integerForKey:kProviderKey];
    self.providerIndex = (savedProvider >= 0 && savedProvider < (NSInteger)self.providerNames.count) ? savedProvider : 0;

    self.modelButton = [UIButton buttonWithType:UIButtonTypeCustom];
    self.modelButton.frame = CGRectMake(0, 0, 140, 32);
    self.modelButton.titleLabel.font = [UIFont boldSystemFontOfSize:16];
    self.modelButton.backgroundColor = [UIColor colorWithWhite:1 alpha:0.18];
    self.modelButton.layer.cornerRadius = 6;
    [self.modelButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [self.modelButton addTarget:self action:@selector(showModelPicker) forControlEvents:UIControlEventTouchUpInside];
    [self updateModelTitle];
    self.navigationItem.titleView = self.modelButton;

    self.navigationItem.leftBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:@"Сброс" style:UIBarButtonItemStyleBordered target:self action:@selector(clearChat)];
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:@"Настр." style:UIBarButtonItemStyleBordered target:self action:@selector(openSettings)];

    CGRect b = self.view.bounds;
    self.table = [[UITableView alloc] initWithFrame:CGRectMake(0, 0, b.size.width, b.size.height - 44)
                                              style:UITableViewStylePlain];
    self.table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.table.dataSource = self;
    self.table.delegate = self;
    self.table.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.table.backgroundColor = [UIColor colorWithWhite:0.9 alpha:1];
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(hideKeyboard)];
    tap.cancelsTouchesInView = NO;
    [self.table addGestureRecognizer:tap];
    [self.view addSubview:self.table];

    self.inputBar = [[UIView alloc] initWithFrame:CGRectMake(0, b.size.height - 44, b.size.width, 44)];
    self.inputBar.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
    self.inputBar.backgroundColor = [UIColor colorWithWhite:0.75 alpha:1];
    [self.view addSubview:self.inputBar];

    self.field = [[UITextField alloc] initWithFrame:CGRectMake(6, 7, b.size.width - 78, 30)];
    self.field.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.field.borderStyle = UITextBorderStyleRoundedRect;
    self.field.font = [UIFont systemFontOfSize:16];
    self.field.returnKeyType = UIReturnKeySend;
    self.field.delegate = self;
    [self.inputBar addSubview:self.field];

    self.sendButton = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    self.sendButton.frame = CGRectMake(b.size.width - 66, 7, 60, 30);
    self.sendButton.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [self.sendButton setTitle:@"Отпр." forState:UIControlStateNormal];
    [self.sendButton addTarget:self action:@selector(send) forControlEvents:UIControlEventTouchUpInside];
    [self.inputBar addSubview:self.sendButton];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardWillChange:)
                                                 name:UIKeyboardWillShowNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardWillChange:)
                                                 name:UIKeyboardWillHideNotification object:nil];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    // после выбора модели в списке OpenRouter провайдер мог измениться
    NSInteger i = [[NSUserDefaults standardUserDefaults] integerForKey:kProviderKey];
    if (i >= 0 && i < (NSInteger)self.providerNames.count) {
        self.providerIndex = i;
        [self updateModelTitle];
    }
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self scrollToBottom:NO];
    if (!self.askedSettings && ![APIClient isConfigured]) {
        self.askedSettings = YES;
        [self openSettings];
    }
}

- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)o { return o == UIInterfaceOrientationPortrait; }
- (BOOL)shouldAutorotate { return NO; }
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskPortrait; }

#pragma mark - Клавиатура

- (void)keyboardWillChange:(NSNotification *)n {
    BOOL show = [n.name isEqualToString:UIKeyboardWillShowNotification];
    CGRect kb = [[n.userInfo objectForKey:UIKeyboardFrameEndUserInfoKey] CGRectValue];
    self.keyboardHeight = show ? kb.size.height : 0;
    NSTimeInterval dur = [[n.userInfo objectForKey:UIKeyboardAnimationDurationUserInfoKey] doubleValue];
    [UIView animateWithDuration:dur animations:^{
        CGRect b = self.view.bounds;
        CGFloat barY = b.size.height - 44 - self.keyboardHeight;
        self.inputBar.frame = CGRectMake(0, barY, b.size.width, 44);
        self.table.frame = CGRectMake(0, 0, b.size.width, barY);
    }];
    [self scrollToBottom:NO];
}

#pragma mark - Таблица

- (CGFloat)maxTextWidth {
    return self.table.bounds.size.width * 0.75 - 24;
}

- (CGSize)sizeForText:(NSString *)text {
    return [text sizeWithFont:[UIFont systemFontOfSize:16]
            constrainedToSize:CGSizeMake([self maxTextWidth], 100000)
                lineBreakMode:NSLineBreakByWordWrapping];
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return self.messages.count; }

- (CGFloat)tableView:(UITableView *)tv heightForRowAtIndexPath:(NSIndexPath *)ip {
    NSString *text = [[self.messages objectAtIndex:ip.row] objectForKey:@"content"];
    return [self sizeForText:text].height + 16 + 8;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    static NSString *cid = @"cell";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:cid];
    UIView *bubble;
    UILabel *label;
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cid];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.backgroundColor = [UIColor clearColor];
        bubble = [[UIView alloc] init];
        bubble.tag = 1;
        bubble.layer.cornerRadius = 12;
        label = [[UILabel alloc] init];
        label.tag = 2;
        label.numberOfLines = 0;
        label.lineBreakMode = NSLineBreakByWordWrapping;
        label.font = [UIFont systemFontOfSize:16];
        label.backgroundColor = [UIColor clearColor];
        [bubble addSubview:label];
        [cell.contentView addSubview:bubble];
    }
    bubble = [cell.contentView viewWithTag:1];
    label = (UILabel *)[bubble viewWithTag:2];

    NSDictionary *m = [self.messages objectAtIndex:ip.row];
    NSString *text = [m objectForKey:@"content"];
    BOOL isUser = [[m objectForKey:@"role"] isEqualToString:@"user"];
    CGSize s = [self sizeForText:text];
    CGFloat bw = s.width + 24;
    CGFloat x = isUser ? tv.bounds.size.width - bw - 8 : 8;
    bubble.frame = CGRectMake(x, 4, bw, s.height + 16);
    bubble.backgroundColor = isUser ? [UIColor colorWithRed:0.23 green:0.51 blue:0.84 alpha:1] : [UIColor whiteColor];
    label.frame = CGRectMake(12, 8, s.width, s.height);
    label.textColor = isUser ? [UIColor whiteColor] : [UIColor blackColor];
    label.text = text;
    return cell;
}

- (void)scrollToBottom:(BOOL)animated {
    if (self.messages.count == 0) return;
    NSIndexPath *ip = [NSIndexPath indexPathForRow:self.messages.count - 1 inSection:0];
    [self.table scrollToRowAtIndexPath:ip atScrollPosition:UITableViewScrollPositionBottom animated:animated];
}

#pragma mark - Действия

- (BOOL)textFieldShouldReturn:(UITextField *)tf {
    [self send];
    return NO;
}

- (void)hideKeyboard {
    [self.field resignFirstResponder];
}

- (void)scrollViewWillBeginDragging:(UIScrollView *)sv {
    [self.field resignFirstResponder];
}

- (void)updateModelTitle {
    NSString *name = [self.providerNames objectAtIndex:self.providerIndex];
    [self.modelButton setTitle:[name stringByAppendingString:@" ▼"] forState:UIControlStateNormal];
}

- (void)showModelPicker {
    [self.field resignFirstResponder];
    NSString *cur = [self.providerNames objectAtIndex:self.providerIndex];
    if ([[self.providers objectAtIndex:self.providerIndex] isEqualToString:@"openrouter"]) {
        NSString *mid = [[NSUserDefaults standardUserDefaults] stringForKey:@"openrouterModel"];
        if (mid.length == 0) mid = @"meta-llama/llama-3.3-70b-instruct:free";
        cur = [cur stringByAppendingFormat:@"\n%@", mid];
    }
    NSString *title = [NSString stringWithFormat:@"Сейчас: %@", cur];
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:title delegate:self
                                              cancelButtonTitle:nil destructiveButtonTitle:nil
                                              otherButtonTitles:nil];
    for (NSString *n in self.providerNames) [sheet addButtonWithTitle:n];
    sheet.cancelButtonIndex = [sheet addButtonWithTitle:@"Отмена"];
    [sheet showInView:self.view];
}

- (void)actionSheet:(UIActionSheet *)sheet clickedButtonAtIndex:(NSInteger)i {
    if (i == sheet.cancelButtonIndex || i < 0 || i >= (NSInteger)self.providerNames.count) return;
    self.providerIndex = i;
    [[NSUserDefaults standardUserDefaults] setInteger:i forKey:kProviderKey];
    [self updateModelTitle];
    if ([[self.providers objectAtIndex:i] isEqualToString:@"openrouter"]) {
        // OpenRouter: открыть список моделей (Free / Paid)
        self.navigationItem.backBarButtonItem =
            [[UIBarButtonItem alloc] initWithTitle:@"Чат" style:UIBarButtonItemStyleBordered target:nil action:nil];
        [self.navigationController pushViewController:[[ModelListViewController alloc] init] animated:YES];
    }
}

- (void)clearChat {
    [self.messages removeAllObjects];
    [self saveHistory];
    [self.table reloadData];
}

- (void)saveHistory {
    [[NSUserDefaults standardUserDefaults] setObject:self.messages forKey:kHistoryKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

- (void)openSettings {
    [self.field resignFirstResponder];
    self.navigationItem.backBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:@"Чат" style:UIBarButtonItemStyleBordered target:nil action:nil];
    [self.navigationController pushViewController:[[SettingsViewController alloc] init] animated:YES];
}

- (void)showError:(NSString *)msg {
    UIAlertView *a = [[UIAlertView alloc] initWithTitle:@"Ошибка" message:msg delegate:nil
                                      cancelButtonTitle:@"OK" otherButtonTitles:nil];
    [a show];
}

- (void)send {
    NSString *text = [self.field.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (text.length == 0 || self.busy) return;
    if (![APIClient isConfigured]) { [self openSettings]; return; }

    self.field.text = @"";
    [self.messages addObject:@{@"role": @"user", @"content": text}];
    NSArray *history = [self.messages copy];
    [self.messages addObject:@{@"role": @"assistant", @"content": @"…"}];
    self.busy = YES;
    [self.table reloadData];
    [self scrollToBottom:YES];

    NSString *provider = [self.providers objectAtIndex:self.providerIndex];
    [APIClient askProvider:provider messages:history completion:^(NSString *reply, NSString *errText) {
        self.busy = NO;
        [self.messages removeLastObject]; // убрать "…"
        if (reply) {
            [self.messages addObject:@{@"role": @"assistant", @"content": reply}];
            [self saveHistory];
        } else {
            [self.messages removeLastObject]; // убрать и сообщение пользователя
            self.field.text = text;
            [self showError:errText];
        }
        [self.table reloadData];
        [self scrollToBottom:YES];
    }];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

@end
