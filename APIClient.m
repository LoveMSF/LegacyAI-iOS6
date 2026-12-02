#import "APIClient.h"

static NSString *Pref(NSString *key) {
    NSString *s = [[NSUserDefaults standardUserDefaults] stringForKey:key];
    s = [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    return s ? s : @"";
}

static NSString *PrefOr(NSString *key, NSString *def) {
    NSString *s = Pref(key);
    return s.length ? s : def;
}

static NSString *NoSlash(NSString *u) {
    while ([u hasSuffix:@"/"]) u = [u substringToIndex:u.length - 1];
    return u;
}

// Приводит адрес в порядок: убирает пробелы, при двух адресах подряд берёт последний,
// без схемы дописывает defaultScheme
static NSString *CleanURL(NSString *u, NSString *defaultScheme) {
    u = [u stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (u.length == 0) return @"";
    NSRange r1 = [u rangeOfString:@"https://" options:NSBackwardsSearch | NSCaseInsensitiveSearch];
    NSRange r2 = [u rangeOfString:@"http://" options:NSBackwardsSearch | NSCaseInsensitiveSearch];
    NSInteger l1 = r1.location == NSNotFound ? -1 : (NSInteger)r1.location;
    NSInteger l2 = r2.location == NSNotFound ? -1 : (NSInteger)r2.location;
    NSInteger loc = l1 > l2 ? l1 : l2;
    if (loc > 0) return [u substringFromIndex:loc];
    if (loc < 0) return [defaultScheme stringByAppendingString:u];
    return u;
}

#pragma mark - HTTP

@interface HTTPJob : NSObject
@property (copy, nonatomic) void (^done)(NSData *data, NSInteger status, NSString *info, NSError *error);
@property (copy, nonatomic) NSString *info;
@property (strong, nonatomic) NSMutableData *buf;
@property (strong, nonatomic) NSURLConnection *conn;
@property (assign, nonatomic) NSInteger status;
@property (assign, nonatomic) BOOL insecure;
@end

@implementation HTTPJob

- (void)connection:(NSURLConnection *)c didReceiveResponse:(NSURLResponse *)r {
    self.status = [r isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)r statusCode] : 0;
    self.buf = [NSMutableData data];
    NSDictionary *hf = [r isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)r allHeaderFields] : nil;
    NSString *ct = [hf objectForKey:@"Content-Type"];
    NSString *ce = [hf objectForKey:@"Content-Encoding"];
    self.info = [NSString stringWithFormat:@"type=%@, enc=%@", ct ? ct : @"-", ce ? ce : @"-"];
}

- (void)connection:(NSURLConnection *)c didReceiveData:(NSData *)d {
    [self.buf appendData:d];
}

- (void)connectionDidFinishLoading:(NSURLConnection *)c {
    self.conn = nil;
    self.done(self.buf, self.status, self.info, nil);
}

- (void)connection:(NSURLConnection *)c didFailWithError:(NSError *)e {
    self.conn = nil;
    self.done(nil, 0, nil, e);
}

- (BOOL)connection:(NSURLConnection *)c canAuthenticateAgainstProtectionSpace:(NSURLProtectionSpace *)ps {
    return self.insecure && [ps.authenticationMethod isEqualToString:NSURLAuthenticationMethodServerTrust];
}

- (void)connection:(NSURLConnection *)c didReceiveAuthenticationChallenge:(NSURLAuthenticationChallenge *)ch {
    if (self.insecure && [ch.protectionSpace.authenticationMethod isEqualToString:NSURLAuthenticationMethodServerTrust]) {
        [ch.sender useCredential:[NSURLCredential credentialForTrust:ch.protectionSpace.serverTrust]
      forAuthenticationChallenge:ch];
    } else {
        [ch.sender continueWithoutCredentialForAuthenticationChallenge:ch];
    }
}

@end

static void PostJSON(NSString *urlStr, NSDictionary *headers, NSDictionary *payload,
                     void (^completion)(NSDictionary *json, NSString *error)) {
    NSURL *url = [NSURL URLWithString:urlStr];
    if (!url || !([url.scheme isEqualToString:@"http"] || [url.scheme isEqualToString:@"https"])) {
        completion(nil, [NSString stringWithFormat:@"Неверный адрес: %@", urlStr]);
        return;
    }

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    req.HTTPMethod = @"POST";
    req.HTTPBody = [NSJSONSerialization dataWithJSONObject:payload options:0 error:nil];
    req.timeoutInterval = 300;
    [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [req setValue:@"identity" forHTTPHeaderField:@"Accept-Encoding"];
    for (NSString *k in headers) {
        [req setValue:[headers objectForKey:k] forHTTPHeaderField:k];
    }

    HTTPJob *job = [[HTTPJob alloc] init];
    // по умолчанию сертификаты не проверяются (у iOS 6 старые корневые сертификаты)
    job.insecure = ![[NSUserDefaults standardUserDefaults] boolForKey:@"strictTLS"];
    job.done = ^(NSData *d, NSInteger status, NSString *info, NSError *err) {
        if (err) { completion(nil, [err localizedDescription]); return; }
        if (status < 200 || status >= 300) {
            NSString *text = d ? [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] : @"";
            if (!text) text = @"";
            if (text.length > 300) text = [text substringToIndex:300];
            completion(nil, [NSString stringWithFormat:@"HTTP %ld: %@", (long)status, text]);
            return;
        }
        id j = d.length ? [NSJSONSerialization JSONObjectWithData:d options:0 error:nil] : nil;
        if (![j isKindOfClass:[NSDictionary class]]) {
            NSString *raw = d ? [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] : @"";
            if (!raw) {
                NSMutableString *hex = [NSMutableString string];
                const unsigned char *bytes = d.bytes;
                for (NSUInteger i = 0; i < MIN(d.length, 12); i++) [hex appendFormat:@"%02x ", bytes[i]];
                completion(nil, [NSString stringWithFormat:@"Не JSON (HTTP %ld, %@, %lu байт). Начало: %@",
                                 (long)status, info, (unsigned long)d.length, hex]);
                return;
            }
            if (raw.length > 250) raw = [raw substringToIndex:250];
            completion(nil, [NSString stringWithFormat:@"Не JSON (HTTP %ld, %@): %@", (long)status, info, raw]);
            return;
        }
        completion(j, nil);
    };
    job.conn = [[NSURLConnection alloc] initWithRequest:req delegate:job startImmediately:YES];
}

static double NumVal(id v) {
    if ([v isKindOfClass:[NSString class]] || [v isKindOfClass:[NSNumber class]]) return [v doubleValue];
    return -1;
}

static void FetchModelsPage(NSString *urlStr, NSMutableArray *acc, int depth,
                            void (^completion)(NSArray *models, NSString *error)) {
    NSURL *url = [NSURL URLWithString:urlStr];
    if (!url) { completion(nil, @"Неверный адрес списка моделей"); return; }

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    req.timeoutInterval = 60;

    HTTPJob *job = [[HTTPJob alloc] init];
    job.insecure = ![[NSUserDefaults standardUserDefaults] boolForKey:@"strictTLS"];
    job.done = ^(NSData *d, NSInteger status, NSString *info, NSError *err) {
        if (err) { completion(nil, [err localizedDescription]); return; }
        if (status < 200 || status >= 300) {
            completion(nil, [NSString stringWithFormat:@"HTTP %ld", (long)status]);
            return;
        }
        id j = d.length ? [NSJSONSerialization JSONObjectWithData:d options:0 error:nil] : nil;
        id data = [j isKindOfClass:[NSDictionary class]] ? [j objectForKey:@"data"] : nil;
        if (![data isKindOfClass:[NSArray class]]) {
            completion(nil, @"Не удалось разобрать список моделей");
            return;
        }
        for (id m in data) {
            if (![m isKindOfClass:[NSDictionary class]]) continue;
            NSString *mid = [m objectForKey:@"id"];
            if (![mid isKindOfClass:[NSString class]] || mid.length == 0) continue;
            NSString *name = [m objectForKey:@"name"];
            if (![name isKindOfClass:[NSString class]] || name.length == 0) name = mid;
            id pricing = [m objectForKey:@"pricing"];
            double pin = -1, pout = -1;
            if ([pricing isKindOfClass:[NSDictionary class]]) {
                pin = NumVal([pricing objectForKey:@"prompt"]);
                pout = NumVal([pricing objectForKey:@"completion"]);
            }
            // бесплатные: цена 0 и там и там, либо суффикс :free; цена -1 (роутеры) считается платной
            BOOL free = (pin == 0 && pout == 0) || [mid hasSuffix:@":free"];
            [acc addObject:@{@"id": mid, @"name": name, @"free": @(free), @"pin": @(pin), @"pout": @(pout)}];
        }
        id links = [j objectForKey:@"links"];
        id next = [links isKindOfClass:[NSDictionary class]] ? [links objectForKey:@"next"] : nil;
        if ([next isKindOfClass:[NSString class]] && [next length] > 0 && depth < 10) {
            NSString *nu = [next hasPrefix:@"http"] ? next : [@"https://openrouter.ai" stringByAppendingString:next];
            FetchModelsPage(nu, acc, depth + 1, completion);
            return;
        }
        NSArray *sorted = [acc sortedArrayUsingComparator:^NSComparisonResult(id a, id b) {
            return [[a objectForKey:@"name"] caseInsensitiveCompare:[b objectForKey:@"name"]];
        }];
        completion(sorted, nil);
    };
    job.conn = [[NSURLConnection alloc] initWithRequest:req delegate:job startImmediately:YES];
}

#pragma mark - API

@implementation APIClient

+ (void)fetchOpenRouterModels:(void (^)(NSArray *models, NSString *error))completion {
    FetchModelsPage(@"https://openrouter.ai/api/v1/models", [NSMutableArray array], 0, completion);
}

+ (BOOL)isConfigured {
    return Pref(@"serverURL").length || Pref(@"claudeKey").length ||
           Pref(@"nvidiaKey").length || Pref(@"googleKey").length || Pref(@"openrouterKey").length;
}

+ (void)askProvider:(NSString *)provider
           messages:(NSArray *)messages
         completion:(void (^)(NSString *reply, NSString *error))completion {

    // Режим через свой сервер (server.py)
    NSString *server = NoSlash(CleanURL(Pref(@"serverURL"), @"http://"));
    if (server.length) {
        NSDictionary *payload = @{@"provider": provider, @"messages": messages};
        PostJSON([server stringByAppendingString:@"/chat"], @{}, payload, ^(NSDictionary *j, NSString *err) {
            if (err) { completion(nil, err); return; }
            if ([j objectForKey:@"error"]) {
                completion(nil, [NSString stringWithFormat:@"%@", [j objectForKey:@"error"]]);
                return;
            }
            NSString *reply = [j objectForKey:@"reply"];
            completion(reply, reply ? nil : @"Пустой ответ");
        });
        return;
    }

    // Прямой режим
    if ([provider isEqualToString:@"claude"]) {
        NSString *key = Pref(@"claudeKey");
        if (!key.length) { completion(nil, @"Не задан ключ Claude (Настройки)"); return; }
        NSString *base = NoSlash(CleanURL(PrefOr(@"claudeBase", @"https://api.anthropic.com"), @"https://"));
        NSDictionary *headers = @{@"x-api-key": key, @"anthropic-version": @"2023-06-01"};
        NSDictionary *payload = @{@"model": PrefOr(@"claudeModel", @"claude-sonnet-5-5"),
                                  @"max_tokens": @1500,
                                  @"messages": messages};
        PostJSON([base stringByAppendingString:@"/v1/messages"], headers, payload, ^(NSDictionary *j, NSString *err) {
            if (err) { completion(nil, err); return; }
            NSMutableString *out = [NSMutableString string];
            id content = [j objectForKey:@"content"];
            if ([content isKindOfClass:[NSArray class]]) {
                for (id blk in content) {
                    if (![blk isKindOfClass:[NSDictionary class]]) continue;
                    NSString *t = [blk objectForKey:@"text"];
                    if ([t isKindOfClass:[NSString class]]) [out appendString:t];
                }
            }
            completion(out.length ? out : nil, out.length ? nil : @"Пустой ответ");
        });

    } else if ([provider isEqualToString:@"nemotron"]) {
        NSString *key = Pref(@"nvidiaKey");
        if (!key.length) { completion(nil, @"Не задан ключ NVIDIA (Настройки)"); return; }
        NSDictionary *headers = @{@"Authorization": [@"Bearer " stringByAppendingString:key]};
        NSDictionary *payload = @{@"model": PrefOr(@"nvidiaModel", @"nvidia/llama-3.3-nemotron-super-49b-v1"),
                                  @"max_tokens": @1500,
                                  @"messages": messages};
        PostJSON(@"https://integrate.api.nvidia.com/v1/chat/completions", headers, payload, ^(NSDictionary *j, NSString *err) {
            if (err) { completion(nil, err); return; }
            NSString *out = nil;
            id choices = [j objectForKey:@"choices"];
            if ([choices isKindOfClass:[NSArray class]] && [choices count] > 0) {
                id first = [choices objectAtIndex:0];
                id msg = [first isKindOfClass:[NSDictionary class]] ? [first objectForKey:@"message"] : nil;
                id c = [msg isKindOfClass:[NSDictionary class]] ? [msg objectForKey:@"content"] : nil;
                if ([c isKindOfClass:[NSString class]]) out = c;
            }
            completion(out.length ? out : nil, out.length ? nil : @"Пустой ответ");
        });

    } else if ([provider isEqualToString:@"openrouter"]) {
        NSString *key = Pref(@"openrouterKey");
        if (!key.length) { completion(nil, @"Не задан ключ OpenRouter (Настройки)"); return; }
        NSDictionary *headers = @{@"Authorization": [@"Bearer " stringByAppendingString:key]};
        NSDictionary *payload = @{@"model": PrefOr(@"openrouterModel", @"meta-llama/llama-3.3-70b-instruct:free"),
                                  @"max_tokens": @1500,
                                  @"messages": messages};
        PostJSON(@"https://openrouter.ai/api/v1/chat/completions", headers, payload, ^(NSDictionary *j, NSString *err) {
            if (err) { completion(nil, err); return; }
            NSString *out = nil;
            id choices = [j objectForKey:@"choices"];
            if ([choices isKindOfClass:[NSArray class]] && [choices count] > 0) {
                id first = [choices objectAtIndex:0];
                id msg = [first isKindOfClass:[NSDictionary class]] ? [first objectForKey:@"message"] : nil;
                id c = [msg isKindOfClass:[NSDictionary class]] ? [msg objectForKey:@"content"] : nil;
                if ([c isKindOfClass:[NSString class]]) out = c;
            }
            completion(out.length ? out : nil, out.length ? nil : @"Пустой ответ");
        });

    } else if ([provider isEqualToString:@"gemini"]) {
        NSString *key = Pref(@"googleKey");
        if (!key.length) { completion(nil, @"Не задан ключ Google (Настройки)"); return; }
        NSMutableArray *contents = [NSMutableArray array];
        for (NSDictionary *m in messages) {
            NSString *role = [[m objectForKey:@"role"] isEqualToString:@"user"] ? @"user" : @"model";
            [contents addObject:@{@"role": role,
                                  @"parts": @[@{@"text": [m objectForKey:@"content"]}]}];
        }
        NSString *url = [NSString stringWithFormat:
            @"https://generativelanguage.googleapis.com/v1beta/models/%@:generateContent",
            PrefOr(@"googleModel", @"gemini-2.5-flash")];
        PostJSON(url, @{@"x-goog-api-key": key}, @{@"contents": contents}, ^(NSDictionary *j, NSString *err) {
            if (err) { completion(nil, err); return; }
            NSMutableString *out = [NSMutableString string];
            id cands = [j objectForKey:@"candidates"];
            if ([cands isKindOfClass:[NSArray class]] && [cands count] > 0) {
                id cand = [cands objectAtIndex:0];
                id content = [cand isKindOfClass:[NSDictionary class]] ? [cand objectForKey:@"content"] : nil;
                id parts = [content isKindOfClass:[NSDictionary class]] ? [content objectForKey:@"parts"] : nil;
                if ([parts isKindOfClass:[NSArray class]]) {
                    for (id part in parts) {
                        if (![part isKindOfClass:[NSDictionary class]]) continue;
                        NSString *t = [part objectForKey:@"text"];
                        if ([t isKindOfClass:[NSString class]]) [out appendString:t];
                    }
                }
            }
            completion(out.length ? out : nil, out.length ? nil : @"Пустой ответ");
        });

    } else {
        completion(nil, @"Неизвестная модель");
    }
}

@end
