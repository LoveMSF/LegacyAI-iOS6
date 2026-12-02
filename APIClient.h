#import <Foundation/Foundation.h>

@interface APIClient : NSObject
// YES, если задан адрес сервера или хотя бы один ключ
+ (BOOL)isConfigured;
// provider: claude | nemotron | gemini. completion вызывается в главном потоке.
+ (void)askProvider:(NSString *)provider
           messages:(NSArray *)messages
         completion:(void (^)(NSString *reply, NSString *error))completion;
// Загружает список всех моделей OpenRouter (публичный запрос, ключ не нужен).
// Каждая модель: id, name, free (BOOL), pin/pout (цена за токен, -1 если неизвестна).
+ (void)fetchOpenRouterModels:(void (^)(NSArray *models, NSString *error))completion;
@end
