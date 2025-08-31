//@run: make install

#import <AppKit/AppKit.h>
#import <objc/runtime.h>
#import "ZKSwizzle.h"

@interface WFHDock_SomeClass : NSObject
@end

@implementation WFHDock_SomeClass

+ (void)someMethod {
   //Do stuff
   ZKOrig(void)
}

+ (void)load {
    NSLog(@"WFHDock: Plugin loaded successfully");
    
    + (void)load {
        ZKSwizzle(WFHDock_SomeClass, SomeClass);
    }
}

@end