#import <XCTest/XCTest.h>
#import "KCVisualizer.h"
#import "KCKeystroke.h"
#import "KCMouseEvent.h"

@interface SvelteVisualizerTests : XCTestCase
@property (nonatomic, strong) id<KCVisualizer> visualizer;
@property (nonatomic, strong) NSDictionary *savedDefaults;
@end

@implementation SvelteVisualizerTests

- (void)setUp {
    [super setUp];
    NSMutableDictionary *saved = [NSMutableDictionary dictionary];
    for (NSString *key in @[@"svelte.displayAll", @"svelte.modifiersOnly"]) {
        saved[key] = [NSUserDefaults.standardUserDefaults objectForKey:key] ?: NSNull.null;
    }
    self.savedDefaults = saved;
    [NSUserDefaults.standardUserDefaults setBool:YES forKey:@"svelte.displayAll"];
    [NSUserDefaults.standardUserDefaults setBool:NO forKey:@"svelte.modifiersOnly"];
    [KCVisualizer loadPluginsFromDirectory:[[NSBundle bundleForClass:self.class] builtInPlugInsPath]];
    self.visualizer = [KCVisualizer visualizerWithName:@"Svelte"];
    XCTAssertNotNil(self.visualizer);
}

- (void)tearDown {
    [self.visualizer deactivateVisualizer:nil];
    self.visualizer = nil;
    [KCVisualizer unloadPlugins];
    for (NSString *key in self.savedDefaults) {
        id value = self.savedDefaults[key];
        if (value == NSNull.null) [NSUserDefaults.standardUserDefaults removeObjectForKey:key];
        else [NSUserDefaults.standardUserDefaults setObject:value forKey:key];
    }
    [super tearDown];
}

- (NSWindow *)window {
    return [(id)self.visualizer valueForKey:@"visualizerWindow"];
}

- (NSView *)overlay {
    return [(id)self.visualizer valueForKey:@"visualizerView"];
}

- (void)setCompact:(BOOL)compact {
    [NSUserDefaults.standardUserDefaults setBool:compact forKey:@"svelte.modifiersOnly"];
    [[NSNotificationCenter defaultCenter] postNotificationName:NSUserDefaultsDidChangeNotification
                                                      object:NSUserDefaults.standardUserDefaults];
}

- (void)typeKey {
    NSEvent *event = [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0
                                   timestamp:0 windowNumber:0 context:nil characters:@"a"
                  charactersIgnoringModifiers:@"a" isARepeat:NO keyCode:0];
    [self.visualizer noteKeyEvent:[KCKeystroke eventWithNSEvent:event]];
}

- (void)attachView:(NSView *)view name:(NSString *)name {
    [view layoutSubtreeIfNeeded];
    NSBitmapImageRep *bitmap = [view bitmapImageRepForCachingDisplayInRect:view.bounds];
    [view cacheDisplayInRect:view.bounds toBitmapImageRep:bitmap];
    NSData *png = [bitmap representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    XCTAttachment *attachment = [XCTAttachment attachmentWithData:png uniformTypeIdentifier:@"public.png"];
    attachment.name = name;
    attachment.lifetime = XCTAttachmentLifetimeKeepAlways;
    [self addAttachment:attachment];
}

- (void)testNormalModeStillDisplaysText {
    XCTAssertEqualWithAccuracy(self.window.frame.size.height, 100, 0.1);
    [self typeKey];
    XCTAssertNotNil([self.overlay valueForKey:@"displayedString"]);
}

- (void)testCompactModePreservesPositionAndHeldModifiers {
    [self.visualizer noteFlagsChanged:NSEventModifierFlagOption];
    CGFloat top = NSMaxY(self.window.frame);
    [self setCompact:YES];
    XCTAssertEqualWithAccuracy(self.window.frame.size.height, 36, 0.1);
    XCTAssertEqualWithAccuracy(self.overlay.bounds.size.height, 36, 0.1);
    XCTAssertEqualWithAccuracy(NSMaxY(self.window.frame), top, 0.1);
    XCTAssertEqual([[self.overlay valueForKey:@"flags"] unsignedIntegerValue], NSEventModifierFlagOption);
    [self attachView:self.overlay name:@"compact-option-held"];
    [self setCompact:NO];
    XCTAssertEqualWithAccuracy(self.window.frame.size.height, 100, 0.1);
    XCTAssertEqualWithAccuracy(NSMaxY(self.window.frame), top, 0.1);
}

- (void)testCompactModeDiscardsTextAndMouseLabels {
    [self typeKey];
    [self setCompact:YES];
    XCTAssertNil([self.overlay valueForKey:@"displayedString"]);
    [self typeKey];
    NSEvent *event = [NSEvent mouseEventWithType:NSEventTypeLeftMouseDown location:NSZeroPoint modifierFlags:0
                                     timestamp:0 windowNumber:0 context:nil eventNumber:1 clickCount:1 pressure:1];
    [self.visualizer noteMouseEvent:[KCMouseEvent eventWithNSEvent:event]];
    XCTAssertNil([self.overlay valueForKey:@"displayedString"]);
    [self setCompact:NO];
    XCTAssertNil([self.overlay valueForKey:@"displayedString"]);
    [self typeKey];
    XCTAssertNotNil([self.overlay valueForKey:@"displayedString"]);
}

- (void)testPreferencesToggleModeAndKeepDisplayAllPreference {
    NSButton *compact = nil;
    NSButton *displayAll = nil;
    for (NSView *view in self.visualizer.preferencesView.subviews) {
        if (![view isKindOfClass:NSButton.class]) continue;
        NSButton *button = (NSButton *)view;
        if ([button.title hasPrefix:@"Modifiers only"]) compact = button;
        if ([button.title hasPrefix:@"Display All"]) displayAll = button;
    }
    XCTAssertNotNil(compact);
    XCTAssertNotNil(displayAll);
    [compact performClick:nil];
    XCTAssertTrue([NSUserDefaults.standardUserDefaults boolForKey:@"svelte.modifiersOnly"]);
    XCTAssertEqualWithAccuracy(self.window.frame.size.height, 36, 0.1);
    XCTAssertFalse(displayAll.enabled);
    [self attachView:self.visualizer.preferencesView name:@"compact-preferences"];
    [compact performClick:nil];
    XCTAssertTrue(displayAll.enabled);
    XCTAssertTrue([NSUserDefaults.standardUserDefaults boolForKey:@"svelte.displayAll"]);
    XCTAssertEqualWithAccuracy(self.window.frame.size.height, 100, 0.1);
}

@end
