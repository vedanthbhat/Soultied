#import "Touches.h"
#import <XCTest/XCTest.h>
#import <objc/runtime.h>

@interface NSObject (SoultiedPrivateTouches)
- (id)initForTouchAtPoint:(CGPoint)point offset:(double)offset;
- (void)moveToPoint:(CGPoint)point atOffset:(double)offset;
- (void)liftUpAtOffset:(double)offset;
- (id)initWithName:(NSString *)name interfaceOrientation:(long long)orientation;
- (void)addPointerEventPath:(id)path;
- (id)eventSynthesizer;
- (void)synthesizeEvent:(id)record completion:(void (^)(BOOL, NSError *))completion;
@end

@implementation Touches

+ (void)dontWaitForQuiet {
    Class c = NSClassFromString(@"XCUIApplicationProcess");
    if (!c) { NSLog(@"CHECK-NOTE no XCUIApplicationProcess"); return; }
    Method one = class_getInstanceMethod(c, NSSelectorFromString(@"waitForQuiescenceIncludingAnimationsIdle:"));
    if (one) method_setImplementation(one, imp_implementationWithBlock(^(id me, BOOL a) {}));
    Method two = class_getInstanceMethod(c, NSSelectorFromString(@"waitForQuiescenceIncludingAnimationsIdle:isPreEvent:"));
    if (two) method_setImplementation(two, imp_implementationWithBlock(^(id me, BOOL a, BOOL b) {}));
    if (!one && !two) NSLog(@"CHECK-NOTE no quiescence methods");
}

+ (BOOL)play:(NSArray<NSArray<NSArray<NSNumber *> *> *> *)fingers wait:(BOOL)wait {
    Class Path = NSClassFromString(@"XCPointerEventPath"), Record = NSClassFromString(@"XCSynthesizedEventRecord");
    if (!Path || !Record || ![XCUIDevice.sharedDevice respondsToSelector:@selector(eventSynthesizer)]) return NO;
    id record = [[Record alloc] initWithName:@"fingers" interfaceOrientation:1];
    double last = 0;
    for (NSArray<NSArray<NSNumber *> *> *finger in fingers) {
        if (finger.count == 0) continue;
        NSArray<NSNumber *> *a = finger.firstObject;
        id path = [[Path alloc] initForTouchAtPoint:CGPointMake(a[0].doubleValue, a[1].doubleValue) offset:a[2].doubleValue];
        double t = a[2].doubleValue;
        for (NSUInteger i = 1; i < finger.count; i++) {
            NSArray<NSNumber *> *p = finger[i];
            t = p[2].doubleValue;
            [path moveToPoint:CGPointMake(p[0].doubleValue, p[1].doubleValue) atOffset:t];
        }
        [path liftUpAtOffset:t + 0.01];
        [record addPointerEventPath:path];
        last = MAX(last, t);
    }
    __block BOOL done = NO, ok = YES;
    [[XCUIDevice.sharedDevice eventSynthesizer] synthesizeEvent:record completion:^(BOOL worked, NSError *error) {
        if (!worked) NSLog(@"CHECK-NOTE touch: %@", error);
        ok = worked;
        done = YES;
    }];
    if (!wait) return YES;
    NSDate *until = [NSDate dateWithTimeIntervalSinceNow:last + 10];
    while (!done && until.timeIntervalSinceNow > 0) [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
    return done && ok;
}

@end
