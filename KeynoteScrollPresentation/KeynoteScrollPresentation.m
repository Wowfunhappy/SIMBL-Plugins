#import <AppKit/AppKit.h>
#import "ZKSwizzle.h"
#import <objc/runtime.h>

// Notification sent when the current slide changes during presentation
// userInfo contains:
//   @"slideUniqueIdentifier" - NSString, stable identifier for the slide (persists across sessions)
NSString *const KeynoteSlideDidChangeNotification = @"KeynoteSlideDidChangeNotification";

@interface NSObject (KeynotePrivateMethods)
- (id)movieRendererAtPoint:(NSPoint)point;
- (BOOL)p_mouseEventIsInHyperlink:(NSEvent *)event hitObject:(id *)hitObject hitRep:(id *)hitRep hitInfo:(id *)hitInfo;

// KNSlideNode methods
- (NSString *)uniqueIdentifier;
@end

@interface KeynoteScrollPresentation_KNMacAnimatedPlaybackContainerView : NSView @end
@implementation KeynoteScrollPresentation_KNMacAnimatedPlaybackContainerView

static BOOL wasOverHyperlink = NO;
static BOOL preventNavigation = YES;
static NSTimeInterval lastScrollTime = 0;
static const NSTimeInterval scrollDebounceInterval = 0.01; // debounce

-(void)mouseMoved:(NSEvent *)event {
	// Prevent cursor changes that interfere with the WacomOverlay app I use for teaching.

	// Check if mouse is over a hyperlink
	BOOL overHyperlink = [self p_mouseEventIsInHyperlink:event hitObject:nil hitRep:nil hitInfo:nil];
	if (overHyperlink) {
		// Over a hyperlink
		wasOverHyperlink = YES;
		ZKOrig(void, event);
		return;
	} else if (wasOverHyperlink) {
		// Just left a hyperlink - call original once to reset cursor
		wasOverHyperlink = NO;
		ZKOrig(void, event);
		return;
	}
	
	// Check if mouse is over a movie
	if ([[NSUserDefaults standardUserDefaults] boolForKey:@"KNShowMovieHUDWhenMouseOver"]) {
		id playbackController = object_getIvar(self, class_getInstanceVariable([self class], "mPlaybackController"));
		NSPoint mouseLocation = [self convertPoint:[event locationInWindow] fromView:nil];
		if ([playbackController movieRendererAtPoint:mouseLocation]) {
			ZKOrig(void, event);
			return;
		}
	}
		
	// Do nothing
}

// Prevent clicking to go to the next slide (unless it's from us)
- (void)mouseDown:(NSEvent *)theEvent {
	if (! preventNavigation) {
		preventNavigation = YES;
		ZKOrig(void, theEvent);
	}
	return;
}

- (void)rightMouseDown:(NSEvent *)theEvent {
	if (! preventNavigation) {
		preventNavigation = YES;
		ZKOrig(void, theEvent);
	}
	return;
}

// Add scroll wheel support for slide navigation. (Only discrete/notched scroll wheels)
- (void)scrollWheel:(NSEvent *)event {
	BOOL isDiscrete = ![event hasPreciseScrollingDeltas];
	if (!isDiscrete) {
		return;
	}
	
	CGFloat deltaY = [event scrollingDeltaY];
	if (fabs(deltaY) < 0.1) {
		return;
	}
	
	// Ignore scroll during slide transitions
	id playbackController = object_getIvar(self, class_getInstanceVariable([self class], "mPlaybackController"));
	if ([playbackController isNonMovieAnimationActive]) {
		return;
	}
	
	NSTimeInterval currentTime = [NSDate timeIntervalSinceReferenceDate];
	if (currentTime - lastScrollTime < scrollDebounceInterval) {
		return;
	}
	
	// Update last scroll time
	lastScrollTime = currentTime;
	
	if (deltaY > 0) {
		preventNavigation = NO;
		[self rightMouseDown:nil];
		
	} else if (deltaY < 0) {
		preventNavigation = NO;
		[self mouseDown:nil];
	}
}

@end


// Swizzle KNPlaybackSession to post notifications on slide change
// Used by Wacom Overlay app, could potentially be used by other apps.
@interface KeynoteScrollPresentation_KNPlaybackSession : NSObject @end
@implementation KeynoteScrollPresentation_KNPlaybackSession

- (void)p_setCurrentSlideNode:(id)slideNode {
	// Call original implementation first
	ZKOrig(void, slideNode);

	if (!slideNode) {
		return;
	}

	// Get slide identifier
	NSString *uniqueIdentifier = [slideNode uniqueIdentifier];
	if (!uniqueIdentifier) {
		return;
	}

	// Build userInfo dictionary
	NSDictionary *userInfo = @{@"slideUniqueIdentifier": uniqueIdentifier};

	// Post notification via distributed notification center for cross-app communication
	[[NSDistributedNotificationCenter defaultCenter]
		postNotificationName:KeynoteSlideDidChangeNotification
		object:nil
		userInfo:userInfo
		deliverImmediately:YES];
}

@end


@implementation NSObject (main)

+ (void)load {
	ZKSwizzle(KeynoteScrollPresentation_KNMacAnimatedPlaybackContainerView, KNMacAnimatedPlaybackContainerView);
	ZKSwizzle(KeynoteScrollPresentation_KNPlaybackSession, KNPlaybackSession);
}

@end