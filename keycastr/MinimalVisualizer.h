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


#import <Cocoa/Cocoa.h>
#import "KCVisualizer.h"

@interface MinimalVisualizerFactory : KCVisualizerFactory <KCVisualizerFactory>
{
}

- (NSString*)visualizerNibName;
- (Class)visualizerClass;
- (NSString*)visualizerName;

@end

@interface MinimalVisualizerView : NSView
{
    NSEventModifierFlags _flags;
    NSString *_characters;
    BOOL _mouse;
}

- (void)noteFlagsChanged:(NSEventModifierFlags)flags;
- (void)noteCharactersChanged:(NSString *)characters;
- (void)noteMouseChanged:(BOOL)pressed;

@end

// Stored in minimal.anchorRight; Left/Right retain their legacy boolean values.
typedef NS_ENUM(NSInteger, MinimalVisualizerAnchor) {
    MinimalVisualizerAnchorLeft = 0,
    MinimalVisualizerAnchorRight = 1,
    MinimalVisualizerAnchorAuto = 2,
};

@interface MinimalVisualizer : KCVisualizer <KCVisualizer>
{
    NSWindow* _visualizerWindow;
    MinimalVisualizerView* _visualizerView;

    MinimalVisualizerAnchor _anchor;
    // Auto resolves to Left or Right. Keep that direction stable as content grows
    // and resolve it again when the window moves or the preference changes.
    MinimalVisualizerAnchor _resolvedAnchor;

    // Last observed font/bezel sizes, used to detect which slider the user moved
    // and to keep font and bezel size coupled (see -userDefaultsDidChange:).
    CGFloat _fontSize;
    CGFloat _bezelSize;
    BOOL _adjustingCoupledSizes;
}

@property (nonatomic, assign) IBOutlet NSView *preferencesView;

- (NSString*)visualizerName;
- (void)deactivateVisualizer:(id)sender;

@end
