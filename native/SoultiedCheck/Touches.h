#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

/// Real fingers for the checks: several at once, sliding, and held while something else happens (XCUITest's own
/// presses are one finger at a time). It uses the same private calls Appium does, so it's only ever in this test target.
@interface Touches : NSObject
/// the app redraws all the time, so never wait for it to go quiet
+ (void)dontWaitForQuiet;
/// Each finger is a list of @[x, y, time]: down at the first, through the rest, up at the last. Comes back when
/// they've all lifted, or straight away if `wait` is NO. NO if this Xcode doesn't have the calls.
+ (BOOL)play:(NSArray<NSArray<NSArray<NSNumber *> *> *> *)fingers wait:(BOOL)wait;
@end
