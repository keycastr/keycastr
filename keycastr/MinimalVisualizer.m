//  Copyright (c) 2023 Colin Gray
//  Copyright (c) 2026 Daniel Costa
//  Copyright (c) 2026 Andrew Kitchen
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

#import "MinimalVisualizer.h"
#import "NSBezierPath+RoundedRect.h"
#import "KCEventTransformer.h"
#import "KCKeystroke.h"
#import "KCMouseEvent.h"
#import "NSUserDefaults+Utility.h"

// Largest font point size, as a fraction of the bezel height, that still fits
// within the bezel (rendered text height is ~1.16x the point size). Font and
// bezel size are coupled to hold this bound so text never overruns the bezel.
// See -enforceFontBezelCoupling.
static CGFloat const kMinimalMaxFontToBezelRatio = 0.85;

// Window position is persisted as the x-coordinate of the anchored edge (the
// right edge when anchored right, otherwise the left edge) plus the vertical
// origin. Storing the anchored edge -- rather than the whole frame -- keeps
// restore correct no matter how much content was showing when the value was
// saved. AppKit's frame autosave stored a full frame instead, which restored the
// wrong position after a ⌘Q that quit the app while glyphs were on screen.
static NSString *const kMinimalAnchorXKey = @"minimal.anchorX";
static NSString *const kMinimalOriginYKey = @"minimal.originY";

@implementation MinimalVisualizerFactory

- (NSString *)visualizerNibName {
    return @"Minimal";
}

- (Class)visualizerClass {
    return [MinimalVisualizer class];
}

- (NSString *)visualizerName {
    return @"Minimal";
}

@end

@implementation MinimalVisualizerView

- (unsigned short)flagsCount  {
    unsigned short count = 0;

	if (_flags & NSEventModifierFlagFunction) {
		count += 1;
	}

    if (_flags & NSEventModifierFlagControl) {
        count += 1;
    }

    if (_flags & NSEventModifierFlagOption) {
        count += 1;
    }

    if (_flags & NSEventModifierFlagShift) {
        count += 1;
    }

    if (_flags & NSEventModifierFlagCommand) {
        count += 1;
    }

    return count;
}

- (void)drawRect:(NSRect)rect {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];

    NSRect frame = self.frame;

    [[NSColor clearColor] setFill];
    NSRectFill(frame);

    if (!_flags && !_characters && !_mouse) return;

    if (frame.size.width > 0) {
        [[ud colorForKey:@"minimal.bezelColor"] setFill];
        NSBezierPath* bp = [NSBezierPath bezierPath];
        [bp appendRoundedRect:frame radius:[ud floatForKey:@"minimal.borderRadius"]];
        [bp fill];
    }

    NSDictionary *attr = [self textAttributes];

    // Laid out right-to-left: mouse, characters, then modifiers in ⌘⇧⌥⌃fn order.
    // Modifier and mouse glyphs each occupy one fixed bezel-sized slot; the key
    // label gets a wider slot when its text needs one (see -characterSlotWidth...).
    CGFloat slotWidth = [ud integerForKey:@"minimal.bezelSize"];
    __block CGFloat x = frame.size.width;
    void (^drawGlyph)(NSString *, CGFloat) = ^(NSString *glyph, CGFloat slot) {
        NSSize size = [glyph sizeWithAttributes:attr];
        CGFloat y = (frame.size.height - size.height) / 2.0;
        x -= slot;
        [glyph drawInRect:NSMakeRect(x, y, slot, size.height) withAttributes:attr];
    };

    if (_mouse) {
        drawGlyph(@"🖱️", slotWidth);
    }
    if (_characters) {
        drawGlyph(_characters, [self characterSlotWidthForAttributes:attr]);
    }
    if (_flags & NSEventModifierFlagCommand) {
        drawGlyph([NSString stringWithUTF8String:"\xe2\x8c\x98\x01"], slotWidth);
    }
    if (_flags & NSEventModifierFlagShift) {
        drawGlyph([NSString stringWithUTF8String:"\xe2\x87\xa7\x01"], slotWidth);
    }
    if (_flags & NSEventModifierFlagOption) {
        drawGlyph([NSString stringWithUTF8String:"\xe2\x8c\xa5\x01"], slotWidth);
    }
    if (_flags & NSEventModifierFlagControl) {
        drawGlyph([NSString stringWithUTF8String:"\xe2\x8c\x83\x01"], slotWidth);
    }
    if (_flags & NSEventModifierFlagFunction) {
        drawGlyph(@"fn", slotWidth);
    }
}

// Text attributes shared by -drawRect: and the label-width measurement so both
// agree on the rendered size of a key label.
- (NSDictionary *)textAttributes {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];

    NSMutableParagraphStyle *ps = [[NSMutableParagraphStyle alloc] init];
    [ps setAlignment:NSTextAlignmentCenter];

    NSShadow *shadow = [[NSShadow alloc] init];
    [shadow setShadowColor:[ud colorForKey:@"minimal.textShadowColor"]];
    [shadow setShadowBlurRadius:2];
    [shadow setShadowOffset:NSMakeSize(2, -2)];

    return @{
        NSFontAttributeName:            [NSFont boldSystemFontOfSize:[ud floatForKey:@"minimal.fontSize"]],
        NSForegroundColorAttributeName: [ud colorForKey:@"minimal.textColor"],
        NSShadowAttributeName:          shadow,
        NSParagraphStyleAttributeName:  ps
    };
}

// Width of the slot that holds the key label. A label can be wider than a single
// bezel slot (e.g. "F10", "esc"), so give it room for its rendered text plus a
// little horizontal padding, never less than one slot. Returns 0 when there is no
// label to draw so the caller allots no space for it.
- (CGFloat)characterSlotWidthForAttributes:(NSDictionary *)attributes {
    if ([_characters stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]].length == 0) {
        return 0;
    }

    CGFloat slotWidth = [[NSUserDefaults standardUserDefaults] integerForKey:@"minimal.bezelSize"];
    CGFloat textWidth = ceil([_characters sizeWithAttributes:attributes].width);
    return MAX(slotWidth, textWidth + round(slotWidth * 0.3));
}

- (void)noteFlagsChanged:(NSEventModifierFlags)flags {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];

    // The modifier preference governs whether ⌘, ⌃, ⌥, and ⇧ are ever shown.
    if (![ud boolForKey:@"minimal.display.modifierKeys"]) {
        flags &= ~(NSEventModifierFlagCommand
                   | NSEventModifierFlagControl
                   | NSEventModifierFlagOption
                   | NSEventModifierFlagShift);
    }
    if (![ud boolForKey:@"minimal.display.includeFunctionKey"]) {
        flags &= ~NSEventModifierFlagFunction;
    }

    _flags = flags;

    [self adjustFrameSize];
}

- (void)noteCharactersChanged:(NSString *)characters {
    // Whether the key label is worth showing is decided by the owning
    // MinimalVisualizer (see -shouldDisplayKeystroke:). Modifier glyphs are
    // tracked independently in _flags.
    _characters = characters;

    [self adjustFrameSize];
}

- (void)noteMouseChanged:(BOOL)pressed {
    _mouse = pressed;
    
    [self adjustFrameSize];
}

- (void)adjustFrameSize {
    CGFloat bezelSize = [[NSUserDefaults standardUserDefaults] integerForKey:@"minimal.bezelSize"];

    // Modifier and mouse glyphs each occupy one fixed slot; the key label gets a
    // variable slot sized to its text so multi-character labels (e.g. "F10") are
    // neither clipped nor padded with a trailing empty bezel box. Must match the
    // slot widths -drawRect: uses.
    CGFloat width = round(bezelSize * ([self flagsCount] + _mouse)
                          + [self characterSlotWidthForAttributes:[self textAttributes]]);

    // Size the view to its content only. The owning MinimalVisualizer is the sole
    // owner of the window frame (position + anchoring); see -charactersDidChange.
    [self setFrame:NSMakeRect(0, 0, width, bezelSize)];
    [self setNeedsDisplay:YES];
}

@end

@implementation MinimalVisualizer

@dynamic preferencesView;

- (NSString *)visualizerName {
    return @"Minimal";
}

- (id)init {
    if (!(self = [super init]))
        return nil;

    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    CGFloat bezelSize = [ud integerForKey:@"minimal.bezelSize"];

    _visualizerWindow = [[NSWindow alloc]
         initWithContentRect:NSMakeRect(bezelSize, bezelSize, 0, bezelSize)
        styleMask:NSWindowStyleMaskBorderless
        backing:NSBackingStoreBuffered
        defer:NO];
    [_visualizerWindow setLevel:NSScreenSaverWindowLevel];
    [_visualizerWindow setBackgroundColor:[NSColor clearColor]];
    [_visualizerWindow setMovableByWindowBackground:YES];
    [_visualizerWindow setOpaque:NO];
    [_visualizerWindow setCollectionBehavior:NSWindowCollectionBehaviorCanJoinAllSpaces];
    [_visualizerWindow setTitle:@"Minimal Visualizer"];

    _visualizerView = [[MinimalVisualizerView alloc] init];
    [_visualizerView noteFlagsChanged:0];
    [_visualizerWindow setContentView:_visualizerView];

    _anchor = [ud integerForKey:@"minimal.anchorRight"];
    [self restoreWindowPosition];
    _resolvedAnchor = [self effectiveAnchor];

    // Seed the size caches and correct any pre-existing config that violates the
    // font/bezel fit constraint (see -enforceFontBezelCoupling).
    [self enforceFontBezelCoupling];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(userDefaultsDidChange:)
                                                 name:NSUserDefaultsDidChangeNotification
                                               object:ud];

    // Persist the anchored edge whenever the user drags the window (and, harmlessly,
    // whenever we re-anchor it ourselves); see -saveWindowPosition.
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(windowDidMove:)
                                                 name:NSWindowDidMoveNotification
                                               object:_visualizerWindow];

    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)showVisualizer:(id)sender {
    [_visualizerWindow orderFront:self];
}

- (void)hideVisualizer:(id)sender {
    [_visualizerWindow orderOut:self];
}

- (void)deactivateVisualizer:(id)sender {
    [_visualizerWindow orderOut:self];
}

- (void)noteFlagsChanged:(NSEventModifierFlags)flags {
    [_visualizerView noteFlagsChanged:flags];
    [self charactersDidChange];
}

- (NSRect)anchorScreenFrame {
    return (_visualizerWindow.screen ?: NSScreen.mainScreen).frame;
}

// Resolve Auto to the edge to pin: Right grows leftward, Left grows rightward.
- (MinimalVisualizerAnchor)effectiveAnchor {
    if (_anchor == MinimalVisualizerAnchorAuto) {
        NSRect frame = _visualizerWindow.frame;
        // Compare the anchored X, not the changing content origin, so a wide
        // keystroke that crosses the midpoint cannot flip the flow back and forth.
        CGFloat x = _resolvedAnchor == MinimalVisualizerAnchorRight ? NSMaxX(frame) : NSMinX(frame);
        return x >= NSMidX([self anchorScreenFrame]) ? MinimalVisualizerAnchorRight : MinimalVisualizerAnchorLeft;
    }
    return _anchor;
}

- (void)charactersDidChange {
    NSRect windowFrame = _visualizerWindow.frame;
    NSSize contentSize = _visualizerView.frame.size;

    if (_resolvedAnchor == MinimalVisualizerAnchorRight) {
        // Right edge fixed; grows/shrinks leftward.
        CGFloat right = NSMaxX(windowFrame);
        windowFrame.size = contentSize;
        windowFrame.origin.x = right - contentSize.width;
    } else {
        // Left edge fixed; grows/shrinks rightward.
        windowFrame.size = contentSize;
    }

    [_visualizerWindow setFrame:windowFrame display:NO];
}

// Places the (empty, zero-width) window so its anchored edge sits at the saved
// position; the first event then grows it from that edge. The anchored edge is
// invariant to content width, so this restores correctly even when the saved
// value was captured with glyphs on screen (e.g. a ⌘Q that quit the app).
- (void)restoreWindowPosition {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    CGFloat bezelSize = [ud integerForKey:@"minimal.bezelSize"];

    NSRect frame = NSMakeRect([ud doubleForKey:kMinimalAnchorXKey],
                              [ud doubleForKey:kMinimalOriginYKey],
                              0, bezelSize);

    // First run has no saved position; fall back to the window's original spot.
    if ([ud objectForKey:kMinimalAnchorXKey] == nil) {
        frame.origin = NSMakePoint(bezelSize, bezelSize);
    }

    // AppKit doesn't keep borderless windows on-screen; guard against a position
    // saved on a display that's since been disconnected.
    NSRect visible = (_visualizerWindow.screen ?: NSScreen.mainScreen).visibleFrame;
    frame.origin.x = MAX(NSMinX(visible), MIN(frame.origin.x, NSMaxX(visible) - frame.size.width));
    frame.origin.y = MAX(NSMinY(visible), MIN(frame.origin.y, NSMaxY(visible) - frame.size.height));
    [_visualizerWindow setFrame:frame display:NO];
}

- (void)saveWindowPosition {
    NSRect frame = _visualizerWindow.frame;
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    [ud setDouble:(_resolvedAnchor == MinimalVisualizerAnchorRight ? NSMaxX(frame) : NSMinX(frame))
           forKey:kMinimalAnchorXKey];
    [ud setDouble:NSMinY(frame) forKey:kMinimalOriginYKey];
}

- (void)windowDidMove:(NSNotification *)notification {
    _resolvedAnchor = [self effectiveAnchor];
    [self saveWindowPosition];
}

// Writes a coupled size through the shared NSUserDefaultsController rather than
// NSUserDefaults directly, so the slider bound to this key in Preferences updates
// live; a plain defaults write leaves the existing Cocoa binding stale.
- (void)setCoupledSizeDefault:(NSString *)key toDouble:(CGFloat)value {
    NSString *keyPath = [@"values." stringByAppendingString:key];
    [[NSUserDefaultsController sharedUserDefaultsController] setValue:@(value) forKeyPath:keyPath];
}

// Holds font point size within kMinimalMaxFontToBezelRatio of the bezel height so
// text never overruns the bezel. Font and bezel stay independent until a change
// crosses the boundary, then the slider the user *didn't* move yields: growing the
// font past the bound grows the bezel to fit; shrinking the bezel past the bound
// shrinks the font to fit. The _adjustingCoupledSizes guard swallows the
// re-entrant notification from writing the counterpart preference.
- (void)enforceFontBezelCoupling {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    CGFloat font = [ud floatForKey:@"minimal.fontSize"];
    CGFloat bezel = [ud floatForKey:@"minimal.bezelSize"];

    BOOL fontChanged = (font != _fontSize);
    BOOL bezelChanged = (bezel != _bezelSize);
    if (!fontChanged && !bezelChanged) {
        return;
    }

    CGFloat maxFont = kMinimalMaxFontToBezelRatio * bezel;
    if (font > maxFont) {
        _adjustingCoupledSizes = YES;
        if (fontChanged && !bezelChanged) {
            bezel = ceil(font / kMinimalMaxFontToBezelRatio);
            [self setCoupledSizeDefault:@"minimal.bezelSize" toDouble:bezel];
        } else {
            font = floor(maxFont);
            [self setCoupledSizeDefault:@"minimal.fontSize" toDouble:font];
        }
        _adjustingCoupledSizes = NO;
    }

    _fontSize = font;
    _bezelSize = bezel;
}

- (void)userDefaultsDidChange:(NSNotification *)notification {
    // Fires for every defaults write (including AppKit's frame autosave and our own
    // coupled-size writes); ignore the writes we make from within this handler.
    if (_adjustingCoupledSizes) {
        return;
    }

    [self enforceFontBezelCoupling];

    _anchor = [[NSUserDefaults standardUserDefaults] integerForKey:@"minimal.anchorRight"];
    // Act only when the resolved direction changes (including Auto mode).
    MinimalVisualizerAnchor resolvedAnchor = [self effectiveAnchor];
    if (resolvedAnchor == _resolvedAnchor) {
        return;
    }
    _resolvedAnchor = resolvedAnchor;

    // Re-anchor now rather than waiting for the next keystroke.
    [self charactersDidChange];
}

// Decides whether a keystroke's base key label should be displayed. Modifier
// glyphs are filtered separately via -noteFlagsChanged:; this governs only the
// non-modifier key label.
- (BOOL)shouldDisplayKeystroke:(KCKeystroke *)keystroke {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];

    BOOL isSpecialKey = [KCEventTransformer.specialKeys objectForKey:@(keystroke.keyCode)] != nil;
    NSString *baseKeyPreference = isSpecialKey
        ? @"minimal.display.specialKeys"
        : @"minimal.display.allKeys";
    if (![ud boolForKey:baseKeyPreference]) {
        return NO;
    }

    NSEventModifierFlags displayModifiers = (NSEventModifierFlagCommand
                                             | NSEventModifierFlagControl
                                             | NSEventModifierFlagOption
                                             | NSEventModifierFlagShift);
    if ((keystroke.modifierFlags & displayModifiers)
        && ![ud boolForKey:@"minimal.display.modifierKeys"]) {
        return NO;
    }

    return YES;
}

- (void)noteKeyEvent:(KCKeystroke *)keystroke {
    if (keystroke.underlyingEvent.isARepeat) {
        return;
    }

    NSString *characters = nil;
    if ([self shouldDisplayKeystroke:keystroke]) {
        characters = [[KCEventTransformer currentTransformer] keyCapForKeystroke:keystroke];
    }
    [_visualizerView noteCharactersChanged:characters];
    [self charactersDidChange];
}

- (void)noteKeyUpEvent:(KCKeycastrEvent *)event {
    [_visualizerView noteCharactersChanged:nil];
    [self charactersDidChange];
}

- (void)noteMouseEvent:(KCMouseEvent *)mouseEvent {
    if (NSEventMaskFromType(mouseEvent.type) & (NSEventMaskLeftMouseDown | NSEventMaskRightMouseDown | NSEventMaskOtherMouseDown)) {
        [_visualizerView noteMouseChanged:YES];
    }
    else if (NSEventMaskFromType(mouseEvent.type) & (NSEventMaskLeftMouseUp | NSEventMaskRightMouseUp | NSEventMaskOtherMouseUp)) {
        [_visualizerView noteMouseChanged:NO];
    }
    
    [self charactersDidChange];
}

+ (NSDictionary<NSString *,NSObject *> *)visualizerDefaults {
    return @{
        @"minimal.display.modifierKeys": @YES,
        @"minimal.display.specialKeys": @YES,
        @"minimal.display.allKeys": @YES,
        @"minimal.display.includeFunctionKey": @YES,
        @"minimal.anchorRight": @(MinimalVisualizerAnchorLeft),
        @"minimal.fontSize": @80.0,
        @"minimal.bezelSize": @100.0,
        @"minimal.borderRadius": @10.0,
        @"minimal.bezelColor": [NSKeyedArchiver archivedDataWithRootObject:[NSColor colorWithCalibratedWhite:0 alpha:0.75]
                                                   requiringSecureCoding:NO
                                                                   error:NULL],
        @"minimal.textColor": [NSKeyedArchiver archivedDataWithRootObject:[NSColor colorWithCalibratedWhite:1 alpha:0.8]
                                                  requiringSecureCoding:NO
                                                                  error:NULL],
        @"minimal.textShadowColor": [NSKeyedArchiver archivedDataWithRootObject:[NSColor blackColor]
                                                          requiringSecureCoding:NO
                                                                          error:NULL],
    };
}

@end
