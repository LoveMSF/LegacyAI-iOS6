#import "ModelListViewController.h"
#import "APIClient.h"

static NSArray *sCache = nil;
static NSString *const kORDefaultModel = @"meta-llama/llama-3.3-70b-instruct:free";

@interface ModelListViewController ()
@property (strong, nonatomic) NSArray *all;
@property (strong, nonatomic) NSArray *shown;
@property (strong, nonatomic) UISegmentedControl *tabs;
@property (strong, nonatomic) UISearchBar *search;
@property (assign, nonatomic) BOOL loading;
@end

@implementation ModelListViewController

- (id)init {
    self = [super initWithStyle:UITableViewStylePlain];
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];

    self.tabs = [[UISegmentedControl alloc] initWithItems:@[@"Free", @"Paid"]];
    self.tabs.segmentedControlStyle = UISegmentedControlStyleBar;
    self.tabs.frame = CGRectMake(0, 0, 180, 30);
    self.tabs.selectedSegmentIndex = 0;
    [self.tabs addTarget:self action:@selector(refilter) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView = self.tabs;
    [self showRefreshButton];

    self.search = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, 320, 44)];
    self.search.delegate = self;
    self.search.placeholder = @"Поиск модели";
    self.search.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.search.autocorrectionType = UITextAutocorrectionTypeNo;
    self.tableView.tableHeaderView = self.search;
    self.tableView.rowHeight = 54;

    if (sCache) {
        self.all = sCache;
        [self updateCounts];
        [self refilter];
    } else {
        [self load];
    }
}

- (void)showRefreshButton {
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh
                                                      target:self action:@selector(load)];
}

- (void)load {
    if (self.loading) return;
    self.loading = YES;
    UIActivityIndicatorView *sp = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhite];
    [sp startAnimating];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:sp];

    [APIClient fetchOpenRouterModels:^(NSArray *models, NSString *error) {
        self.loading = NO;
        [self showRefreshButton];
        if (models) {
            sCache = models;
            self.all = models;
            [self updateCounts];
            [self refilter];
        } else {
            UIAlertView *a = [[UIAlertView alloc] initWithTitle:@"Не удалось загрузить список"
                                                        message:error delegate:nil
                                              cancelButtonTitle:@"OK" otherButtonTitles:nil];
            [a show];
        }
    }];
}

- (void)updateCounts {
    NSUInteger free = 0;
    for (NSDictionary *m in self.all) if ([[m objectForKey:@"free"] boolValue]) free++;
    [self.tabs setTitle:[NSString stringWithFormat:@"Free %lu", (unsigned long)free] forSegmentAtIndex:0];
    [self.tabs setTitle:[NSString stringWithFormat:@"Paid %lu", (unsigned long)(self.all.count - free)] forSegmentAtIndex:1];
}

- (void)refilter {
    BOOL wantFree = (self.tabs.selectedSegmentIndex == 0);
    NSString *q = [[self.search.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] lowercaseString];
    NSMutableArray *out = [NSMutableArray array];
    for (NSDictionary *m in self.all) {
        if ([[m objectForKey:@"free"] boolValue] != wantFree) continue;
        if (q.length) {
            NSString *hay = [[NSString stringWithFormat:@"%@ %@", [m objectForKey:@"id"], [m objectForKey:@"name"]] lowercaseString];
            if ([hay rangeOfString:q].location == NSNotFound) continue;
        }
        [out addObject:m];
    }
    self.shown = out;
    [self.tableView reloadData];
}

#pragma mark - Поиск

- (void)searchBar:(UISearchBar *)sb textDidChange:(NSString *)text { [self refilter]; }
- (void)searchBarSearchButtonClicked:(UISearchBar *)sb { [sb resignFirstResponder]; }
- (void)scrollViewWillBeginDragging:(UIScrollView *)sv { [self.search resignFirstResponder]; }

#pragma mark - Таблица

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return self.shown.count; }

- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s {
    if (self.all.count == 0) return nil;
    return self.tabs.selectedSegmentIndex == 0
        ? @"Бесплатные: есть лимиты запросов, нужен ключ OpenRouter"
        : @"Платные: расходуют баланс OpenRouter";
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    static NSString *cid = @"model";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
        cell.textLabel.font = [UIFont boldSystemFontOfSize:15];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:12];
    }
    NSDictionary *m = [self.shown objectAtIndex:ip.row];
    NSString *mid = [m objectForKey:@"id"];
    double pin = [[m objectForKey:@"pin"] doubleValue];
    double pout = [[m objectForKey:@"pout"] doubleValue];

    cell.textLabel.text = [m objectForKey:@"name"];
    if (![[m objectForKey:@"free"] boolValue] && pin >= 0 && pout >= 0) {
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@  •  $%.2f / $%.2f за 1M", mid, pin * 1000000.0, pout * 1000000.0];
    } else {
        cell.detailTextLabel.text = mid;
    }

    NSString *cur = [[NSUserDefaults standardUserDefaults] stringForKey:@"openrouterModel"];
    if (cur.length == 0) cur = kORDefaultModel;
    cell.accessoryType = [mid isEqualToString:cur] ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    NSDictionary *m = [self.shown objectAtIndex:ip.row];
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    [d setObject:[m objectForKey:@"id"] forKey:@"openrouterModel"];
    [d setInteger:3 forKey:@"provider"];   // 3 = OpenRouter
    [d synchronize];
    [self.navigationController popViewControllerAnimated:YES];
}

@end
