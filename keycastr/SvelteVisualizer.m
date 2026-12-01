//	Copyright (c) 2009 Stephen Deken
//	Copyright (c) 2014-2024 Andrew Kitchen
//
//	All rights reserved.
// 
//	Redistribution and use in source and binary forms, with or without modification,
//	are permitted provided that the following conditions are met:
//
//	*	Redistributions of source code must retain the above copyright notice, this
//		list of conditions and the following disclaimer.
//	*	Redistributions in binary form must reproduce the above copyright notice,
//		this list of conditions and the following disclaimer in the documentation
//		and/or other materials provided with the distribution.
//	*	Neither the name KeyCastr nor the names of its contributors may be used to
//		endorse or promote products derived from this software without specific
//		prior written permission.
//
//	THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
//	AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
//	WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED.
//	IN NO EVENT SHALL THE COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT,
//	INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING,
//	BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
//	DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF
//	LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE
//	OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF
//	ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.


#import "SvelteVisualizer.h"
#import "NSBezierPath+RoundedRect.h"
#import "KCKeycastrEvent.h"
#import "KCKeystroke.h"
#import "KCMouseEvent.h"

@implementation SvelteVisualizerFactory

-(NSString*) visualizerNibName
{
	return @"Svelte";
}

-(Class) visualizerClass
{
	return [SvelteVisualizer class];
}

-(NSString*) visualizerName
{
	return @"Svelte";
}

@end

@implementation SvelteVisualizerView {
    NSEventModifierFlags _flags;
	NSString *_displayedString;
}

@synthesize modifiersOnly = _modifiersOnly;

- (void)setModifiersOnly:(BOOL)modifiersOnly
{
    if (_modifiersOnly == modifiersOnly) return;
    _modifiersOnly = modifiersOnly;
    [_displayedString autorelease];
    _displayedString = nil;
    [self setNeedsDisplay:YES];
}

-(void) drawRect:(NSRect)rect
{
	NSRect frame = self.bounds;
	[[NSColor clearColor] setFill];
	NSRectFill(frame);

	float oneQuarter = floorf(frame.size.width / 4);
    CGFloat modifierHeight = self.modifiersOnly ? frame.size.height : 30.0;

	[[NSColor colorWithCalibratedWhite:0 alpha:0.85] setFill];
	NSBezierPath* bp = [NSBezierPath bezierPath];
	[bp appendRoundedRect:frame radius:16];
	if (!self.modifiersOnly) {
        [bp appendBezierPathWithRect:NSMakeRect(0,30,frame.size.width,1)];
    }
	[bp appendBezierPathWithRect:NSMakeRect(oneQuarter*1,0,1,modifierHeight)];
	[bp appendBezierPathWithRect:NSMakeRect(oneQuarter*2,0,1,modifierHeight)];
	[bp appendBezierPathWithRect:NSMakeRect(oneQuarter*3,0,1,modifierHeight)];
	[bp fill];
	
	NSMutableParagraphStyle* ps = [[NSMutableParagraphStyle alloc] init];
    [ps setAlignment:NSTextAlignmentCenter];
	
	NSString* shiftKeyString = [NSString stringWithUTF8String:"\xe2\x87\xa7\x01"];
	NSString* controlKeyString = [NSString stringWithUTF8String:"\xe2\x8c\x83\x01"];
	NSString* altKeyString = [NSString stringWithUTF8String:"\xe2\x8c\xa5\x01"];
	NSString* commandKeyString = [NSString stringWithUTF8String:"\xe2\x8c\x98\x01"];
	NSShadow* shadow = [[[NSShadow alloc] init] autorelease];
	[shadow setShadowColor:[NSColor blackColor]];
	[shadow setShadowBlurRadius:2];
	[shadow setShadowOffset:NSMakeSize(2,-2)];

	NSSize size;
	NSMutableDictionary* attr = [NSMutableDictionary dictionaryWithObjectsAndKeys:
		[NSFont boldSystemFontOfSize:16], NSFontAttributeName,
		[NSColor whiteColor], NSForegroundColorAttributeName,
		shadow, NSShadowAttributeName,
		[ps autorelease], NSParagraphStyleAttributeName,
        nil];

    if (_flags & NSEventModifierFlagShift)
		[attr setObject:[NSColor whiteColor] forKey:NSForegroundColorAttributeName];
	else
		[attr setObject:[NSColor colorWithCalibratedWhite:1 alpha:0.5] forKey:NSForegroundColorAttributeName];
	size = [shiftKeyString sizeWithAttributes:attr];
	[shiftKeyString drawInRect:NSMakeRect(0,(modifierHeight - size.height) / 2.0,oneQuarter,size.height) withAttributes:attr];

    if (_flags & NSEventModifierFlagControl)
		[attr setObject:[NSColor whiteColor] forKey:NSForegroundColorAttributeName];
	else
		[attr setObject:[NSColor colorWithCalibratedWhite:1 alpha:0.5] forKey:NSForegroundColorAttributeName];
	size = [controlKeyString sizeWithAttributes:attr];
	[controlKeyString drawInRect:NSMakeRect(oneQuarter,(modifierHeight - size.height) / 2.0,oneQuarter,size.height) withAttributes:attr];

    if (_flags & NSEventModifierFlagOption)
		[attr setObject:[NSColor whiteColor] forKey:NSForegroundColorAttributeName];
	else
		[attr setObject:[NSColor colorWithCalibratedWhite:1 alpha:0.5] forKey:NSForegroundColorAttributeName];
	size = [altKeyString sizeWithAttributes:attr];
	[altKeyString drawInRect:NSMakeRect(oneQuarter*2,(modifierHeight - size.height) / 2.0,oneQuarter,size.height) withAttributes:attr];

    if (_flags & NSEventModifierFlagCommand)
		[attr setObject:[NSColor whiteColor] forKey:NSForegroundColorAttributeName];
	else
		[attr setObject:[NSColor colorWithCalibratedWhite:1 alpha:0.5] forKey:NSForegroundColorAttributeName];
	size = [commandKeyString sizeWithAttributes:attr];
	[commandKeyString drawInRect:NSMakeRect(oneQuarter*3,(modifierHeight - size.height) / 2.0,oneQuarter,size.height) withAttributes:attr];
	
	if (!self.modifiersOnly && _displayedString != nil)
	{
		[attr setObject:[NSColor whiteColor] forKey:NSForegroundColorAttributeName];
		float fontSize = 48;
		[attr setObject:[NSFont systemFontOfSize:fontSize] forKey:NSFontAttributeName];
		
		size = [_displayedString sizeWithAttributes:attr];
		while (size.width > frame.size.width - 10)
		{
			fontSize -= 1.0;
			[attr setObject:[NSFont systemFontOfSize:fontSize] forKey:NSFontAttributeName];
			size = [_displayedString sizeWithAttributes:attr];
		}
		[_displayedString drawInRect:NSMakeRect(0,30+(frame.size.height-30 - size.height)/2.0,frame.size.width,size.height) withAttributes:attr];
	}
}

- (void)noteKeyEvent:(KCKeycastrEvent *)event
{
    if (self.modifiersOnly) return;
    if (_displayedString) {
        [_displayedString autorelease];
        _displayedString = [[_displayedString stringByAppendingString:[event convertToString]] retain];


        if (_displayedString.length > 6) {
            NSRange range = NSMakeRange(_displayedString.length - 6, 6);
            [_displayedString autorelease];
            _displayedString = [[_displayedString substringWithRange:range] retain];
        }
    }
    else {
        _displayedString = [[event convertToString] retain];
    }
	[self setNeedsDisplay:YES];
}

-(void) noteFlagsChanged:(NSEventModifierFlags)flags
{
    [_displayedString autorelease];
    _displayedString = nil;
    _flags = flags;
	[self setNeedsDisplay:YES];
}

@end


@interface SvelteVisualizer ()

@property (nonatomic, assign) BOOL displayAll;
@property (nonatomic, assign) BOOL modifiersOnly;

- (void)readPreferences;

@end

@implementation SvelteVisualizer {
	NSWindow *_visualizerWindow;
	SvelteVisualizerView *_visualizerView;
    id _preferencesObserver;
}

@synthesize modifiersOnly = _modifiersOnly;

-(NSString*) visualizerName
{
	return @"Svelte";
}

-(id) init
{
    if (!(self = [super init]))
        return nil;
    
    NSRect r = { 10, 10, 200, 100 };
    _visualizerWindow = [[NSWindow alloc] initWithContentRect:r
                                                    styleMask:NSWindowStyleMaskBorderless
                                                      backing:NSBackingStoreBuffered
                                                        defer:NO];
    [_visualizerWindow setLevel:NSScreenSaverWindowLevel];
    [_visualizerWindow setBackgroundColor:[NSColor clearColor]];
    [_visualizerWindow setMovableByWindowBackground:YES];
    [_visualizerWindow setFrame:r display:NO];
    [_visualizerWindow setFrameAutosaveName:@"svelte visualizerFrame"];
    [_visualizerWindow setFrameUsingName:@"svelte visualizerFrame"];
    [_visualizerWindow setOpaque:NO];
    [_visualizerWindow setCollectionBehavior:NSWindowCollectionBehaviorCanJoinAllSpaces];
    
    _visualizerView = [[SvelteVisualizerView alloc] initWithFrame:NSMakeRect(0, 0, 200, 100)];
    _visualizerView.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    [_visualizerWindow setContentView:_visualizerView];
    
    [self readPreferences];
    __weak typeof(self) weakSelf = self;
    _preferencesObserver = [[[NSNotificationCenter defaultCenter]
        addObserverForName:NSUserDefaultsDidChangeNotification
                    object:NSUserDefaults.standardUserDefaults
                     queue:NSOperationQueue.mainQueue
                usingBlock:^(NSNotification *notification) {
                    [weakSelf readPreferences];
                }] retain];

    return self;
}

- (void)dealloc {
    if (_preferencesObserver) {
        [[NSNotificationCenter defaultCenter] removeObserver:_preferencesObserver];
        [_preferencesObserver release];
    }
    [_visualizerWindow release];
    [_visualizerView release];
    [super dealloc];
}

- (void)readPreferences
{
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    self.displayAll = [defaults boolForKey:@"svelte.displayAll"];
    self.modifiersOnly = [defaults boolForKey:@"svelte.modifiersOnly"];
}

- (void)setModifiersOnly:(BOOL)modifiersOnly
{
    _modifiersOnly = modifiersOnly;
    _visualizerView.modifiersOnly = modifiersOnly;
    NSRect frame = _visualizerWindow.frame;
    CGFloat height = modifiersOnly ? 36.0 : 100.0;
    if (frame.size.height == height) return;
    // Preserve the top edge when hiding or restoring the text area.
    frame.origin.y += frame.size.height - height;
    frame.size.height = height;
    [_visualizerWindow setFrame:frame display:YES];
}

-(void) showVisualizer:(id)sender
{
	[_visualizerWindow orderFront:self];
}

-(void) hideVisualizer:(id)sender
{
	[_visualizerWindow orderOut:self];
}

-(void) deactivateVisualizer:(id)sender
{
	[_visualizerWindow orderOut:self];
}

- (void)noteKeyEvent:(KCKeystroke *)keystroke
{
	if (!_displayAll && ![keystroke isCommand])
		return;
	[_visualizerView noteKeyEvent:keystroke];
}

- (void)noteMouseEvent:(KCMouseEvent *)mouseEvent
{
    if (_modifiersOnly) return;
    NSEventMask eventMask = NSEventMaskFromType(mouseEvent.type);
    if (eventMask & (NSEventMaskLeftMouseDown | NSEventMaskRightMouseDown | NSEventMaskOtherMouseDown)) {
        [_visualizerView noteKeyEvent:mouseEvent];
    }

    if (eventMask & (NSEventMaskLeftMouseUp | NSEventMaskRightMouseUp | NSEventMaskOtherMouseUp)) {
        [_visualizerView noteFlagsChanged:mouseEvent.modifierFlags];
    }

}

- (void)noteFlagsChanged:(NSEventModifierFlags)flags
{
	[_visualizerView noteFlagsChanged:flags];
}

+ (NSDictionary<NSString *, NSObject *> *)visualizerDefaults {
    return @{ @"svelte.displayAll": @YES, @"svelte.modifiersOnly": @NO };
}

@end
