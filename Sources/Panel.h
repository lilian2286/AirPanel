#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
@interface APDisplay : NSObject
@property(nonatomic, readonly) uint32_t identifier;
@property(nonatomic, readonly) BOOL online;
@property(nonatomic, readonly) BOOL active;
@property(nonatomic, readonly) BOOL mainDisplay;
@property(nonatomic, readonly) NSString *modeSummary;
@property(nonatomic, readonly) BOOL onlyActiveScreen;
- (void)disconnect;
- (BOOL)configureWidth:(uint32_t)width height:(uint32_t)height retina:(BOOL)retina
    NS_SWIFT_NAME(configure(width:height:retina:));
@end
NS_ASSUME_NONNULL_END
