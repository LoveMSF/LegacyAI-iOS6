#import <Foundation/Foundation.h>

@interface APIClient : NSObject
+ (BOOL)isConfigured;
+ (void)askProvider:(NSString *)provider
           messages:(NSArray *)messages
         completion:(void (^)(NSString *reply, NSString *error))completion;
+ (void)fetchOpenRouterModels:(void (^)(NSArray *models, NSString *error))completion;
@end
