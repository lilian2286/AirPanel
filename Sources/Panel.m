#import "Panel.h"
#import <CoreGraphics/CoreGraphics.h>

// Private CoreGraphics interfaces are resolved at runtime. Keep them out of the Swift UI.
@interface APDescriptor : NSObject
@property(nonatomic, copy) NSString *name;
@property(nonatomic) unsigned int vendorID, productID, serialNum, maxPixelsWide, maxPixelsHigh;
@property(nonatomic) CGSize sizeInMillimeters;
@property(nonatomic) CGPoint redPrimary, greenPrimary, bluePrimary, whitePoint;
@property(nonatomic, strong) dispatch_queue_t queue;
@end
@interface APMode : NSObject
- (instancetype)initWithWidth:(unsigned int)width height:(unsigned int)height refreshRate:(double)rate;
@end
@interface APSettings : NSObject
@property(nonatomic) unsigned int hiDPI;
@property(nonatomic, copy) NSArray *modes;
@end
@interface APVirtualScreen : NSObject
- (instancetype)initWithDescriptor:(APDescriptor *)descriptor;
@property(nonatomic, readonly) CGDirectDisplayID displayID;
- (bool)applySettings:(APSettings *)settings;
@end

@implementation APDisplay {
    APVirtualScreen *_screen;
}
- (uint32_t)identifier { return _screen.displayID; }
- (BOOL)online { return self.identifier && CGDisplayIsOnline(self.identifier) == 1; }
- (BOOL)active { return self.identifier && CGDisplayIsActive(self.identifier) == 1; }
- (BOOL)mainDisplay { return self.identifier && self.identifier == CGMainDisplayID(); }
- (BOOL)onlyActiveScreen {
    CGDirectDisplayID ids[32];
    uint32_t count = 0;
    if (CGGetActiveDisplayList(32, ids, &count) != kCGErrorSuccess) return YES;
    for (uint32_t i = 0; i < count; i++) {
        if (ids[i] != self.identifier && !CGDisplayMirrorsDisplay(ids[i])) return NO;
    }
    return YES;
}
- (NSString *)modeSummary {
    CGDisplayModeRef mode = self.online ? CGDisplayCopyDisplayMode(self.identifier) : NULL;
    if (!mode) return @"";
    NSString *s = [NSString stringWithFormat:@"%zu × %zu%@ · %.0f Hz",
        CGDisplayModeGetWidth(mode), CGDisplayModeGetHeight(mode),
        CGDisplayModeGetPixelWidth(mode) > CGDisplayModeGetWidth(mode) ? @" HiDPI" : @"",
        CGDisplayModeGetRefreshRate(mode)];
    CGDisplayModeRelease(mode);
    return s;
}
- (void)disconnect { _screen = nil; }
- (BOOL)configureWidth:(uint32_t)width height:(uint32_t)height retina:(BOOL)retina {
    @try {
        APMode *mode = [[NSClassFromString(@"CGVirtualDisplayMode") alloc]
                        initWithWidth:width height:height refreshRate:60.0];
        APSettings *settings = [NSClassFromString(@"CGVirtualDisplaySettings") new];
        if (!mode || !settings) return NO;
        settings.hiDPI = retina ? 1 : 0;
        settings.modes = @[mode];
        APVirtualScreen *candidate = _screen;
        if (!candidate) {
            APDescriptor *d = [NSClassFromString(@"CGVirtualDisplayDescriptor") new];
            if (!d) return NO;
            d.name = @"AirPanel";
            d.vendorID = 0x4150;
            d.productID = 0x2601;
            d.serialNum = 0x41500001;
            d.queue = dispatch_get_main_queue();
            d.maxPixelsWide = 5120;
            d.maxPixelsHigh = 2880;
            d.sizeInMillimeters = CGSizeMake(597, 336);
            d.whitePoint = CGPointMake(0.3127, 0.3290);
            d.redPrimary = CGPointMake(0.640, 0.330);
            d.greenPrimary = CGPointMake(0.300, 0.600);
            d.bluePrimary = CGPointMake(0.150, 0.060);
            candidate = [[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:d];
        }
        if (!candidate.displayID || ![candidate applySettings:settings]) return NO;
        _screen = candidate;
        return YES;
    } @catch (NSException *e) {
        NSLog(@"AirPanel: %@", e.reason);
        return NO;
    }
}
@end
