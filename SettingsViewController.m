#import "SettingsViewController.h"

@interface SettingsViewController ()
@property (strong, nonatomic) NSArray *sections;
@property (strong, nonatomic) NSMutableDictionary *fields;
@end

@implementation SettingsViewController

- (id)init {
    self = [super initWithStyle:UITableViewStyleGrouped];
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Настройки";
    self.fields = [NSMutableDictionary dictionary];
    self.sections = @[
        @{@"title": @"Ключи API", @"rows": @[
            @{@"key": @"claudeKey", @"title": @"Claude", @"ph": @"ключ Anthropic или прокси"},
            @{@"key": @"nvidiaKey", @"title": @"Nemotron", @"ph": @"ключ NVIDIA"},
            @{@"key": @"googleKey", @"title": @"Gemini", @"ph": @"ключ Google"}]},
        @{@"title": @"OpenRouter", @"rows": @[
            @{@"key": @"openrouterKey", @"title": @"Ключ", @"ph": @"ключ OpenRouter (sk-or-...)"},
            @{@"key": @"openrouterModel", @"title": @"Модель", @"ph": @"meta-llama/llama-3.3-70b-instruct:free"}]},
        @{@"title": @"Адреса", @"rows": @[
            @{@"key": @"claudeBase", @"title": @"Claude URL", @"ph": @"https://api.anthropic.com"},
            @{@"key": @"serverURL", @"title": @"Сервер", @"ph": @"пусто = напрямую"}]},
        @{@"title": @"Модели", @"rows": @[
            @{@"key": @"claudeModel", @"title": @"Claude", @"ph": @"claude-sonnet-5-5"},
            @{@"key": @"nvidiaModel", @"title": @"Nemotron", @"ph": @"nvidia/llama-3.3-nemotron-super-49b-v1"},
            @{@"key": @"googleModel", @"title": @"Gemini", @"ph": @"gemini-2.5-flash"}]}
    ];
}

- (void)save {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    for (NSString *key in self.fields) {
        UITextField *tf = [self.fields objectForKey:key];
        NSString *v = [tf.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (v.length) [d setObject:v forKey:key];
        else [d removeObjectForKey:key];
    }
    [d synchronize];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self save];
}

- (void)strictChanged:(UISwitch *)sw {
    [[NSUserDefaults standardUserDefaults] setBool:sw.on forKey:@"strictTLS"];
}

- (BOOL)textFieldShouldReturn:(UITextField *)tf {
    [tf resignFirstResponder];
    return NO;
}

- (void)textFieldDidEndEditing:(UITextField *)tf {
    [self save];
}

#pragma mark - Table

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv {
    return self.sections.count + 1;
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    if (s == (NSInteger)self.sections.count) return 1;
    return [[[self.sections objectAtIndex:s] objectForKey:@"rows"] count];
}

- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s {
    if (s == (NSInteger)self.sections.count) return @"Безопасность";
    return [[self.sections objectAtIndex:s] objectForKey:@"title"];
}

- (NSString *)tableView:(UITableView *)tv titleForFooterInSection:(NSInteger)s {
    if (s == (NSInteger)self.sections.count) {
        return @"Выключено: сертификаты сервера не проверяются. Это нужно для iOS 6, но менее безопасно.";
    }
    NSString *t = [[self.sections objectAtIndex:s] objectForKey:@"title"];
    if ([t isEqualToString:@"OpenRouter"]) {
        return @"Модели с суффиксом :free бесплатны. Нужен бесплатный ключ с openrouter.ai, карта не требуется.";
    }
    if ([t isEqualToString:@"Адреса"]) {
        return @"Если указан адрес сервера, все запросы идут через него. Чтобы работать напрямую, оставь поле «Сервер» пустым.";
    }
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.textLabel.font = [UIFont boldSystemFontOfSize:14];

    if (ip.section == (NSInteger)self.sections.count) {
        cell.textLabel.text = @"Проверять сертификаты";
        UISwitch *sw = [[UISwitch alloc] init];
        sw.on = [[NSUserDefaults standardUserDefaults] boolForKey:@"strictTLS"];
        [sw addTarget:self action:@selector(strictChanged:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
        return cell;
    }

    NSDictionary *row = [[[self.sections objectAtIndex:ip.section] objectForKey:@"rows"] objectAtIndex:ip.row];
    NSString *key = [row objectForKey:@"key"];
    cell.textLabel.text = [row objectForKey:@"title"];

    UITextField *tf = [[UITextField alloc] initWithFrame:CGRectMake(105, 12, 185, 22)];
    tf.font = [UIFont systemFontOfSize:14];
    tf.placeholder = [row objectForKey:@"ph"];
    tf.text = [[NSUserDefaults standardUserDefaults] stringForKey:key];
    tf.autocapitalizationType = UITextAutocapitalizationTypeNone;
    tf.autocorrectionType = UITextAutocorrectionTypeNo;
    tf.clearButtonMode = UITextFieldViewModeWhileEditing;
    tf.returnKeyType = UIReturnKeyDone;
    tf.delegate = self;
    [cell.contentView addSubview:tf];
    [self.fields setObject:tf forKey:key];
    return cell;
}

@end
