//  Copyright (c) 2026 Colin Gray
//  All rights reserved.
//
//  Redistribution and use in source and binary forms, with or without modification,
//  are permitted provided that the following conditions are met:
//
//  *   Redistributions of source code must retain the above copyright notice, this
//      list of conditions and the following disclaimer.
//  *   Redistributions in binary form must reproduce the above copyright notice,
//      this list of conditions and the following disclaimer in the documentation
//      and/or other materials provided with the distribution.
//  *   Neither the name KeyCastr nor the names of its contributors may be used to
//      endorse or promote products derived from this software without specific
//      prior written permission.
//
//  THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
//  AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
//  WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED.
//  IN NO EVENT SHALL THE COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT,
//  INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING,
//  BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
//  DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF
//  LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE
//  OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF
//  ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

#import <XCTest/XCTest.h>
#import "MinimalVisualizer.h"
#import <KCVisualizer/KCKeystroke.h>

@interface MinimalVisualizer (MinimalVisualizerTests)
- (BOOL)shouldDisplayKeystroke:(KCKeystroke *)keystroke;
- (MinimalVisualizerAnchor)effectiveAnchor;
- (void)charactersDidChange;
- (void)windowDidMove:(NSNotification *)notification;
- (void)userDefaultsDidChange:(NSNotification *)notification;
@end

@interface MinimalVisualizerView (MinimalVisualizerTests)
- (unsigned short)flagsCount;
@end

@interface MinimalAnchorTestVisualizer : MinimalVisualizer
@property NSRect testScreenFrame;
@property (readonly) NSWindow *testWindow;
- (void)configureWithAnchor:(MinimalVisualizerAnchor)anchor x:(CGFloat)x screenFrame:(NSRect)screenFrame;
- (void)resizeContentToWidth:(CGFloat)width;
@end

@implementation MinimalAnchorTestVisualizer
- (NSWindow *)testWindow { return _visualizerWindow; }
- (NSRect)anchorScreenFrame { return self.testScreenFrame; }

- (void)configureWithAnchor:(MinimalVisualizerAnchor)anchor x:(CGFloat)x screenFrame:(NSRect)screenFrame {
    // Skip visualizer init: no defaults observers or visible windows in these tests.
    self.testScreenFrame = screenFrame;
    _visualizerWindow = [[NSWindow alloc]
        initWithContentRect:NSMakeRect(x, 100, 0, 100)
        styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
    _visualizerView = [[MinimalVisualizerView alloc] initWithFrame:NSMakeRect(0, 0, 0, 100)];
    _anchor = anchor;
    _resolvedAnchor = [self effectiveAnchor];
}

- (void)resizeContentToWidth:(CGFloat)width {
    [_visualizerView setFrameSize:NSMakeSize(width, 100)];
    [self charactersDidChange];
}
@end

@interface MinimalVisualizerTests : XCTestCase
@property (nonatomic, strong) MinimalVisualizer *visualizer;
@property (nonatomic, strong) NSDictionary<NSString *, id> *savedDefaults;
@end

@implementation MinimalVisualizerTests

static NSArray<NSString *> *displayPreferenceKeys(void) {
    return @[
        @"minimal.display.modifierKeys",
        @"minimal.display.specialKeys",
        @"minimal.display.allKeys",
    ];
}

- (void)setUp {
    [super setUp];

    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    [defaults registerDefaults:MinimalVisualizer.visualizerDefaults];
    NSMutableDictionary *savedDefaults = [NSMutableDictionary dictionary];
    NSArray *keys = [displayPreferenceKeys() arrayByAddingObjectsFromArray:@[
        @"minimal.anchorRight", @"minimal.anchorX", @"minimal.originY"
    ]];
    for (NSString *key in keys) {
        savedDefaults[key] = [defaults objectForKey:key] ?: NSNull.null;
    }
    for (NSString *key in displayPreferenceKeys()) {
        [defaults setBool:YES forKey:key];
    }
    self.savedDefaults = savedDefaults;

    // The filter is stateless. Avoid -init here because it creates and observes a
    // visualizer window, which is unrelated to these preference tests.
    self.visualizer = [MinimalVisualizer alloc];
    XCTAssertNotNil(self.visualizer);
}

- (void)tearDown {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    [self.savedDefaults enumerateKeysAndObjectsUsingBlock:^(NSString *key, id value, BOOL *stop) {
        if (value == NSNull.null) {
            [defaults removeObjectForKey:key];
        } else {
            [defaults setObject:value forKey:key];
        }
    }];

    self.visualizer = nil;
    [super tearDown];
}

- (KCKeystroke *)keystrokeWithKeyCode:(unsigned short)keyCode
                            modifiers:(NSEventModifierFlags)modifiers
                            characters:(NSString *)characters {
    NSEvent *event = [NSEvent keyEventWithType:NSEventTypeKeyDown
                                      location:NSZeroPoint
                                 modifierFlags:modifiers
                                     timestamp:NSDate.timeIntervalSinceReferenceDate
                                  windowNumber:0
                                       context:nil
                                    characters:characters
                   charactersIgnoringModifiers:characters
                                     isARepeat:NO
                                       keyCode:keyCode];
    return [[KCKeystroke alloc] initWithNSEvent:event];
}

- (MinimalAnchorTestVisualizer *)anchorVisualizer:(MinimalVisualizerAnchor)anchor
                                               x:(CGFloat)x
                                     screenFrame:(NSRect)screenFrame {
    [NSApplication sharedApplication];
    MinimalAnchorTestVisualizer *visualizer = [MinimalAnchorTestVisualizer alloc];
    [visualizer configureWithAnchor:anchor x:x screenFrame:screenFrame];
    return visualizer;
}

- (void)testAutoResolvesOnBothSidesAndAtMidpoint {
    NSRect screen = NSMakeRect(0, 0, 1000, 800);
    XCTAssertEqual([[self anchorVisualizer:MinimalVisualizerAnchorAuto x:499 screenFrame:screen] effectiveAnchor],
                   MinimalVisualizerAnchorLeft);
    XCTAssertEqual([[self anchorVisualizer:MinimalVisualizerAnchorAuto x:500 screenFrame:screen] effectiveAnchor],
                   MinimalVisualizerAnchorRight);
    XCTAssertEqual([[self anchorVisualizer:MinimalVisualizerAnchorAuto x:501 screenFrame:screen] effectiveAnchor],
                   MinimalVisualizerAnchorRight);
}

- (void)testAutoUsesTheCurrentScreensOrigin {
    for (NSNumber *origin in @[@(-1500), @1000]) {
        NSRect screen = NSMakeRect(origin.doubleValue, 0, 1000, 800);
        XCTAssertEqual([[self anchorVisualizer:MinimalVisualizerAnchorAuto x:NSMidX(screen) - 1 screenFrame:screen] effectiveAnchor],
                       MinimalVisualizerAnchorLeft);
        XCTAssertEqual([[self anchorVisualizer:MinimalVisualizerAnchorAuto x:NSMidX(screen) screenFrame:screen] effectiveAnchor],
                       MinimalVisualizerAnchorRight);
    }
}

- (void)testManualAnchorsIgnoreScreenHalf {
    NSRect screen = NSMakeRect(0, 0, 1000, 800);
    XCTAssertEqual([[self anchorVisualizer:MinimalVisualizerAnchorLeft x:900 screenFrame:screen] effectiveAnchor],
                   MinimalVisualizerAnchorLeft);
    XCTAssertEqual([[self anchorVisualizer:MinimalVisualizerAnchorRight x:100 screenFrame:screen] effectiveAnchor],
                   MinimalVisualizerAnchorRight);
}

- (void)testAutoKeepsAnchorStableWhenContentCrossesMidpoint {
    NSRect screen = NSMakeRect(0, 0, 1000, 800);
    for (NSNumber *position in @[@400, @600]) {
        CGFloat x = position.doubleValue;
        MinimalAnchorTestVisualizer *visualizer = [self anchorVisualizer:MinimalVisualizerAnchorAuto x:x screenFrame:screen];
        for (NSNumber *width in @[@300, @100, @0, @400]) {
            [visualizer resizeContentToWidth:width.doubleValue];
            // Match the notification sent by AppKit when resizing moves the origin.
            [visualizer windowDidMove:nil];
            NSRect frame = visualizer.testWindow.frame;
            CGFloat anchorX = x < 500 ? NSMinX(frame) : NSMaxX(frame);
            XCTAssertEqualWithAccuracy(anchorX, x, 0.01);
            XCTAssertEqual([visualizer effectiveAnchor], x < 500 ? MinimalVisualizerAnchorLeft : MinimalVisualizerAnchorRight);
            XCTAssertEqualWithAccuracy([NSUserDefaults.standardUserDefaults doubleForKey:@"minimal.anchorX"], x, 0.01);
        }
    }
}

- (void)testAutoUpdatesWhenDraggedAcrossMidpoint {
    MinimalAnchorTestVisualizer *visualizer = [self anchorVisualizer:MinimalVisualizerAnchorAuto x:100
                                                       screenFrame:NSMakeRect(0, 0, 1000, 800)];
    [visualizer resizeContentToWidth:100];
    [visualizer.testWindow setFrameOrigin:NSMakePoint(700, 100)];
    [visualizer windowDidMove:nil];
    [visualizer resizeContentToWidth:200];
    XCTAssertEqualWithAccuracy(NSMaxX(visualizer.testWindow.frame), 800, 0.01);

    [visualizer.testWindow setFrameOrigin:NSMakePoint(100, 100)];
    [visualizer windowDidMove:nil];
    [visualizer resizeContentToWidth:300];
    XCTAssertEqualWithAccuracy(NSMinX(visualizer.testWindow.frame), 100, 0.01);
}

- (void)testAnchorPreferenceSupportsLegacyBooleansAndAuto {
    MinimalAnchorTestVisualizer *visualizer = [self anchorVisualizer:MinimalVisualizerAnchorLeft x:750
                                                       screenFrame:NSMakeRect(0, 0, 1000, 800)];
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    for (NSNumber *mode in @[@YES, @NO, @(MinimalVisualizerAnchorAuto)]) {
        [defaults setObject:mode forKey:@"minimal.anchorRight"];
        [visualizer userDefaultsDidChange:nil];
        XCTAssertEqual([visualizer effectiveAnchor], mode.integerValue == MinimalVisualizerAnchorLeft
                       ? MinimalVisualizerAnchorLeft : MinimalVisualizerAnchorRight);
    }
}

- (void)testSpecialKeyPreferenceFiltersModifiedSpecialKeys {
    [NSUserDefaults.standardUserDefaults setBool:NO forKey:@"minimal.display.specialKeys"];

    KCKeystroke *optionLeft = [self keystrokeWithKeyCode:123
                                               modifiers:NSEventModifierFlagOption
                                               characters:@""];
    KCKeystroke *commandLeft = [self keystrokeWithKeyCode:123
                                                modifiers:NSEventModifierFlagCommand
                                                characters:@""];

    XCTAssertFalse([self.visualizer shouldDisplayKeystroke:optionLeft]);
    XCTAssertFalse([self.visualizer shouldDisplayKeystroke:commandLeft]);
}

- (void)testAllKeysPreferenceFiltersModifiedRegularKeys {
    [NSUserDefaults.standardUserDefaults setBool:NO forKey:@"minimal.display.allKeys"];

    KCKeystroke *controlA = [self keystrokeWithKeyCode:0
                                             modifiers:NSEventModifierFlagControl
                                             characters:@"a"];

    XCTAssertFalse([self.visualizer shouldDisplayKeystroke:controlA]);
}

- (void)testModifierKeysPreferenceFiltersModifiedKeyLabels {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSArray<KCKeystroke *> *modifiedKeys = @[
        [self keystrokeWithKeyCode:0 modifiers:NSEventModifierFlagCommand characters:@"a"],
        [self keystrokeWithKeyCode:0 modifiers:NSEventModifierFlagControl characters:@"a"],
        [self keystrokeWithKeyCode:0 modifiers:NSEventModifierFlagOption characters:@"a"],
        [self keystrokeWithKeyCode:0 modifiers:NSEventModifierFlagShift characters:@"A"],
    ];

    [defaults setBool:NO forKey:@"minimal.display.modifierKeys"];
    for (KCKeystroke *keystroke in modifiedKeys) {
        XCTAssertFalse([self.visualizer shouldDisplayKeystroke:keystroke]);
    }

    [defaults setBool:YES forKey:@"minimal.display.modifierKeys"];
    for (KCKeystroke *keystroke in modifiedKeys) {
        XCTAssertTrue([self.visualizer shouldDisplayKeystroke:keystroke]);
    }
}

- (void)testModifierKeysPreferenceFiltersAllModifierGlyphs {
    MinimalVisualizerView *view = [[MinimalVisualizerView alloc] init];
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSEventModifierFlags modifiers = (NSEventModifierFlagCommand
                                      | NSEventModifierFlagControl
                                      | NSEventModifierFlagOption
                                      | NSEventModifierFlagShift);

    [defaults setBool:NO forKey:@"minimal.display.modifierKeys"];
    [view noteFlagsChanged:modifiers];
    XCTAssertEqual(view.flagsCount, 0);

    [defaults setBool:YES forKey:@"minimal.display.modifierKeys"];
    [view noteFlagsChanged:modifiers];
    XCTAssertEqual(view.flagsCount, 4);
}

@end
