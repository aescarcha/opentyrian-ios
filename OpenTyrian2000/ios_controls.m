/*
 * iOS Virtual Controls Overlay
 *
 * Adds a transparent UIKit overlay on top of SDL2's window with:
 * - Virtual joystick (bottom-left) -> arrow key events
 * - Right-click button (bottom-right) -> SDL_BUTTON_RIGHT
 * - Both-click button (bottom-right) -> SDL_BUTTON_LEFT + SDL_BUTTON_RIGHT
 * - ESC button (top-left) -> SDL_SCANCODE_ESCAPE
 * - Keyboard toggle button (top-right) -> shows/hides iOS keyboard
 */

#ifdef TARGET_IOS

#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#include "SDL.h"
#include "SDL_syswm.h"

static NSString *timestamp(void) {
    static NSDateFormatter *fmt = nil;
    if (!fmt) {
        fmt = [[NSDateFormatter alloc] init];
        fmt.dateFormat = @"HH:mm:ss.SSS";
    }
    return [fmt stringFromDate:[NSDate date]];
}

#define TSLOG(fmt, ...) NSLog(@"[%@] " fmt, timestamp(), ##__VA_ARGS__)

// ---------------------------------------------------------------------------
// MARK: - ControlButton
// ---------------------------------------------------------------------------

@interface ControlButton : UIView
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, copy) void (^onPress)(void);
@property (nonatomic, copy) void (^onRelease)(void);
@end

@implementation ControlButton

- (instancetype)initWithDiameter:(CGFloat)diameter title:(NSString *)title {
    self = [super initWithFrame:CGRectMake(0, 0, diameter, diameter)];
    if (self) {
        self.backgroundColor = [UIColor colorWithRed:68/255.0 green:170/255.0 blue:255/255.0 alpha:0.3];
        self.layer.cornerRadius = diameter / 2.0;
        self.layer.borderWidth = 2.0;
        self.layer.borderColor = [UIColor colorWithRed:68/255.0 green:170/255.0 blue:255/255.0 alpha:0.6].CGColor;
        self.clipsToBounds = YES;

        _label = [[UILabel alloc] initWithFrame:self.bounds];
        _label.text = title;
        _label.textColor = [UIColor whiteColor];
        _label.textAlignment = NSTextAlignmentCenter;
        _label.font = [UIFont boldSystemFontOfSize:14];
        _label.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self addSubview:_label];
    }
    return self;
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    self.backgroundColor = [UIColor colorWithRed:68/255.0 green:170/255.0 blue:255/255.0 alpha:0.6];
    if (self.onPress) self.onPress();
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    self.backgroundColor = [UIColor colorWithRed:68/255.0 green:170/255.0 blue:255/255.0 alpha:0.3];
    if (self.onRelease) self.onRelease();
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    self.backgroundColor = [UIColor colorWithRed:68/255.0 green:170/255.0 blue:255/255.0 alpha:0.3];
    if (self.onRelease) self.onRelease();
}

@end

// ---------------------------------------------------------------------------
// MARK: - VirtualJoystick
// ---------------------------------------------------------------------------

@interface VirtualJoystick : UIView
@property (nonatomic, strong) UIView *stick;
@property (nonatomic, assign) BOOL upPressed;
@property (nonatomic, assign) BOOL downPressed;
@property (nonatomic, assign) BOOL leftPressed;
@property (nonatomic, assign) BOOL rightPressed;
@end

@implementation VirtualJoystick

- (instancetype)initWithDiameter:(CGFloat)diameter {
    self = [super initWithFrame:CGRectMake(0, 0, diameter, diameter)];
    if (self) {
        self.backgroundColor = [UIColor colorWithRed:68/255.0 green:170/255.0 blue:255/255.0 alpha:0.3];
        self.layer.cornerRadius = diameter / 2.0;
        self.layer.borderWidth = 2.0;
        self.layer.borderColor = [UIColor colorWithRed:68/255.0 green:170/255.0 blue:255/255.0 alpha:0.6].CGColor;
        self.multipleTouchEnabled = NO;

        CGFloat stickSize = diameter * 0.4;
        _stick = [[UIView alloc] initWithFrame:CGRectMake((diameter - stickSize) / 2,
                                                          (diameter - stickSize) / 2,
                                                          stickSize, stickSize)];
        _stick.backgroundColor = [UIColor colorWithRed:68/255.0 green:170/255.0 blue:255/255.0 alpha:0.6];
        _stick.layer.cornerRadius = stickSize / 2.0;
        _stick.userInteractionEnabled = NO;
        [self addSubview:_stick];
    }
    return self;
}

- (void)updateStickWithTouch:(UITouch *)touch {
    CGPoint loc = [touch locationInView:self];
    CGFloat radius = self.bounds.size.width / 2.0;
    CGFloat dx = loc.x - radius;
    CGFloat dy = loc.y - radius;
    CGFloat dist = sqrtf(dx * dx + dy * dy);
    CGFloat maxDist = radius - self.stick.bounds.size.width / 2.0;

    if (dist > maxDist) {
        dx = dx / dist * maxDist;
        dy = dy / dist * maxDist;
    }

    self.stick.center = CGPointMake(radius + dx, radius + dy);

    CGFloat nx = dx / maxDist;
    CGFloat ny = dy / maxDist;
    CGFloat deadZone = 0.3;

    BOOL newUp    = (ny < -deadZone);
    BOOL newDown  = (ny >  deadZone);
    BOOL newLeft  = (nx < -deadZone);
    BOOL newRight = (nx >  deadZone);

    if (newUp != self.upPressed) {
        self.upPressed = newUp;
        [self pushKeyEvent:newUp scancode:SDL_SCANCODE_UP sym:SDLK_UP];
    }
    if (newDown != self.downPressed) {
        self.downPressed = newDown;
        [self pushKeyEvent:newDown scancode:SDL_SCANCODE_DOWN sym:SDLK_DOWN];
    }
    if (newLeft != self.leftPressed) {
        self.leftPressed = newLeft;
        [self pushKeyEvent:newLeft scancode:SDL_SCANCODE_LEFT sym:SDLK_LEFT];
    }
    if (newRight != self.rightPressed) {
        self.rightPressed = newRight;
        [self pushKeyEvent:newRight scancode:SDL_SCANCODE_RIGHT sym:SDLK_RIGHT];
    }
}

- (void)pushKeyEvent:(BOOL)pressed scancode:(SDL_Scancode)sc sym:(SDL_Keycode)sym {
    SDL_Event event;
    SDL_memset(&event, 0, sizeof(event));
    event.type = pressed ? SDL_KEYDOWN : SDL_KEYUP;
    event.key.keysym.scancode = sc;
    event.key.keysym.sym = sym;
    event.key.state = pressed ? SDL_PRESSED : SDL_RELEASED;
    SDL_PushEvent(&event);
}

- (void)releaseAllKeys {
    if (self.upPressed) {
        self.upPressed = NO;
        [self pushKeyEvent:NO scancode:SDL_SCANCODE_UP sym:SDLK_UP];
    }
    if (self.downPressed) {
        self.downPressed = NO;
        [self pushKeyEvent:NO scancode:SDL_SCANCODE_DOWN sym:SDLK_DOWN];
    }
    if (self.leftPressed) {
        self.leftPressed = NO;
        [self pushKeyEvent:NO scancode:SDL_SCANCODE_LEFT sym:SDLK_LEFT];
    }
    if (self.rightPressed) {
        self.rightPressed = NO;
        [self pushKeyEvent:NO scancode:SDL_SCANCODE_RIGHT sym:SDLK_RIGHT];
    }
}

- (void)resetStick {
    CGFloat radius = self.bounds.size.width / 2.0;
    self.stick.center = CGPointMake(radius, radius);
    [self releaseAllKeys];
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    self.backgroundColor = [UIColor colorWithRed:68/255.0 green:170/255.0 blue:255/255.0 alpha:0.5];
    [self updateStickWithTouch:[touches anyObject]];
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [self updateStickWithTouch:[touches anyObject]];
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    self.backgroundColor = [UIColor colorWithRed:68/255.0 green:170/255.0 blue:255/255.0 alpha:0.3];
    [self resetStick];
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    self.backgroundColor = [UIColor colorWithRed:68/255.0 green:170/255.0 blue:255/255.0 alpha:0.3];
    [self resetStick];
}

@end

// ---------------------------------------------------------------------------
// MARK: - VirtualControlsOverlay
// ---------------------------------------------------------------------------

@interface VirtualControlsOverlay : UIView
@property (nonatomic, strong) VirtualJoystick *joystick;
@property (nonatomic, strong) ControlButton *bothClickButton;
@property (nonatomic, strong) ControlButton *rightClickButton;
@property (nonatomic, strong) ControlButton *escButton;
@property (nonatomic, strong) ControlButton *keyboardButton;
@property (nonatomic, strong) UIView *loadingOverlay;
@property (nonatomic, assign) BOOL keyboardInitialized;
- (void)showLoadingIndicator;
- (void)hideLoadingIndicator;
@end

@implementation VirtualControlsOverlay

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.multipleTouchEnabled = YES;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

        [self setupControls];
    }
    return self;
}

- (void)setupControls {
    // Joystick (bottom-left, 120pt)
    _joystick = [[VirtualJoystick alloc] initWithDiameter:120];
    _joystick.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_joystick];

    // Both-click button "L+R" (bottom-right, 60pt)
    _bothClickButton = [[ControlButton alloc] initWithDiameter:60 title:@"L+R"];
    _bothClickButton.translatesAutoresizingMaskIntoConstraints = NO;
    _bothClickButton.onPress = ^{
        [self pushMouseButton:SDL_BUTTON_LEFT pressed:YES];
        [self pushMouseButton:SDL_BUTTON_RIGHT pressed:YES];
    };
    _bothClickButton.onRelease = ^{
        [self pushMouseButton:SDL_BUTTON_LEFT pressed:NO];
        [self pushMouseButton:SDL_BUTTON_RIGHT pressed:NO];
    };
    [self addSubview:_bothClickButton];

    // Right-click button "R" (bottom-right, above L+R)
    _rightClickButton = [[ControlButton alloc] initWithDiameter:60 title:@"R"];
    _rightClickButton.translatesAutoresizingMaskIntoConstraints = NO;
    _rightClickButton.onPress = ^{
        [self pushMouseButton:SDL_BUTTON_RIGHT pressed:YES];
    };
    _rightClickButton.onRelease = ^{
        [self pushMouseButton:SDL_BUTTON_RIGHT pressed:NO];
    };
    [self addSubview:_rightClickButton];

    // ESC button (top-left, 60pt)
    _escButton = [[ControlButton alloc] initWithDiameter:60 title:@"ESC"];
    _escButton.translatesAutoresizingMaskIntoConstraints = NO;
    _escButton.onPress = ^{
        SDL_Event event;
        SDL_memset(&event, 0, sizeof(event));
        event.type = SDL_KEYDOWN;
        event.key.keysym.scancode = SDL_SCANCODE_ESCAPE;
        event.key.keysym.sym = SDLK_ESCAPE;
        event.key.state = SDL_PRESSED;
        SDL_PushEvent(&event);
    };
    _escButton.onRelease = ^{
        SDL_Event event;
        SDL_memset(&event, 0, sizeof(event));
        event.type = SDL_KEYUP;
        event.key.keysym.scancode = SDL_SCANCODE_ESCAPE;
        event.key.keysym.sym = SDLK_ESCAPE;
        event.key.state = SDL_RELEASED;
        SDL_PushEvent(&event);
    };
    [self addSubview:_escButton];

    // Keyboard toggle button (top-right, 60pt)
    _keyboardButton = [[ControlButton alloc] initWithDiameter:60 title:@"KB"];
    _keyboardButton.translatesAutoresizingMaskIntoConstraints = NO;
    __weak typeof(self) weakSelf = self;
    _keyboardButton.onRelease = ^{
        typeof(self) strongSelf = weakSelf;
        if (!strongSelf) return;

        TSLOG(@"KB toggle: SDL_IsTextInputActive=%d, initialized=%d",
              SDL_IsTextInputActive(), strongSelf.keyboardInitialized);

        if (SDL_IsTextInputActive()) {
            TSLOG(@"KB: calling SDL_StopTextInput");
            SDL_StopTextInput();
            TSLOG(@"KB: active now = %d", SDL_IsTextInputActive());
        } else if (!strongSelf.keyboardInitialized) {
            // First activation — SDL_StartTextInput blocks for several seconds
            // while iOS initializes the keyboard service. Show a loader first,
            // then defer the blocking call so UIKit can render the indicator.
            TSLOG(@"KB: first activation, showing loader");
            [strongSelf showLoadingIndicator];

            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                TSLOG(@"KB: calling SDL_StartTextInput (first time)");
                SDL_StartTextInput();
                strongSelf.keyboardInitialized = YES;
                [strongSelf hideLoadingIndicator];
                TSLOG(@"KB: active now = %d", SDL_IsTextInputActive());

                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                               dispatch_get_main_queue(), ^{
                    [[AVAudioSession sharedInstance] setActive:YES error:nil];
                });
            });
            return;
        } else {
            TSLOG(@"KB: calling SDL_StartTextInput");
            SDL_StartTextInput();
            TSLOG(@"KB: active now = %d", SDL_IsTextInputActive());
        }

        // Reactivate audio session after a short delay
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [[AVAudioSession sharedInstance] setActive:YES error:nil];
        });
    };
    [self addSubview:_keyboardButton];

    [self setupConstraints];
}

- (void)showLoadingIndicator {
    if (_loadingOverlay) return;

    _loadingOverlay = [[UIView alloc] initWithFrame:self.bounds];
    _loadingOverlay.backgroundColor = [UIColor colorWithWhite:0 alpha:0.5];
    _loadingOverlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

    UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc]
        initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleLarge];
    spinner.color = [UIColor whiteColor];
    spinner.translatesAutoresizingMaskIntoConstraints = NO;
    [spinner startAnimating];
    [_loadingOverlay addSubview:spinner];

    UILabel *label = [[UILabel alloc] init];
    label.text = NSLocalizedString(@"Loading keyboard...", nil);
    label.textColor = [UIColor whiteColor];
    label.font = [UIFont systemFontOfSize:16 weight:UIFontWeightMedium];
    label.textAlignment = NSTextAlignmentCenter;
    label.translatesAutoresizingMaskIntoConstraints = NO;
    [_loadingOverlay addSubview:label];

    [NSLayoutConstraint activateConstraints:@[
        [spinner.centerXAnchor constraintEqualToAnchor:_loadingOverlay.centerXAnchor],
        [spinner.centerYAnchor constraintEqualToAnchor:_loadingOverlay.centerYAnchor constant:-15],
        [label.centerXAnchor constraintEqualToAnchor:_loadingOverlay.centerXAnchor],
        [label.topAnchor constraintEqualToAnchor:spinner.bottomAnchor constant:10],
    ]];

    [self addSubview:_loadingOverlay];
}

- (void)hideLoadingIndicator {
    [_loadingOverlay removeFromSuperview];
    _loadingOverlay = nil;
}

- (void)setupConstraints {
    UILayoutGuide *safe = self.safeAreaLayoutGuide;

    [NSLayoutConstraint activateConstraints:@[
        // Joystick: bottom-left
        [_joystick.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:20],
        [_joystick.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-20],
        [_joystick.widthAnchor constraintEqualToConstant:120],
        [_joystick.heightAnchor constraintEqualToConstant:120],

        // Both-click (L+R): bottom-right
        [_bothClickButton.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-10],
        [_bothClickButton.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-80],
        [_bothClickButton.widthAnchor constraintEqualToConstant:60],
        [_bothClickButton.heightAnchor constraintEqualToConstant:60],

        // Right-click (R): above and to the left of L+R
        [_rightClickButton.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-45],
        [_rightClickButton.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-150],
        [_rightClickButton.widthAnchor constraintEqualToConstant:60],
        [_rightClickButton.heightAnchor constraintEqualToConstant:60],

        // ESC: top-left
        [_escButton.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:10],
        [_escButton.topAnchor constraintEqualToAnchor:safe.topAnchor constant:10],
        [_escButton.widthAnchor constraintEqualToConstant:60],
        [_escButton.heightAnchor constraintEqualToConstant:60],

        // Keyboard: top-right
        [_keyboardButton.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-10],
        [_keyboardButton.topAnchor constraintEqualToAnchor:safe.topAnchor constant:10],
        [_keyboardButton.widthAnchor constraintEqualToConstant:60],
        [_keyboardButton.heightAnchor constraintEqualToConstant:60],
    ]];
}

- (void)pushMouseButton:(Uint8)button pressed:(BOOL)pressed {
    SDL_Event event;
    SDL_memset(&event, 0, sizeof(event));
    event.type = pressed ? SDL_MOUSEBUTTONDOWN : SDL_MOUSEBUTTONUP;
    event.button.button = button;
    event.button.state = pressed ? SDL_PRESSED : SDL_RELEASED;
    event.button.clicks = 1;
    event.button.x = 160;
    event.button.y = 100;
    SDL_PushEvent(&event);
}

// Pass through touches that don't hit any control subview.
// When loading overlay is visible, intercept all touches.
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (_loadingOverlay) return _loadingOverlay;

    for (UIView *subview in self.subviews) {
        CGPoint subviewPoint = [subview convertPoint:point fromView:self];
        UIView *result = [subview hitTest:subviewPoint withEvent:event];
        if (result) return result;
    }
    return nil;
}

@end

// ---------------------------------------------------------------------------
// MARK: - C Interface
// ---------------------------------------------------------------------------

static VirtualControlsOverlay *s_overlay = nil;

void ios_controls_init(SDL_Window *window) {
    if (s_overlay) return;

    TSLOG(@"ios_controls_init called");

    // Ensure text input starts off
    if (SDL_IsTextInputActive()) {
        SDL_StopTextInput();
    }

    SDL_SysWMinfo info;
    SDL_VERSION(&info.version);
    if (!SDL_GetWindowWMInfo(window, &info)) {
        TSLOG(@"SDL_GetWindowWMInfo failed: %s", SDL_GetError());
        return;
    }

    UIWindow *uiWindow = info.info.uikit.window;
    if (!uiWindow) {
        TSLOG(@"UIWindow is nil");
        return;
    }

    // We're on the main thread (SDL_main runs on main thread on iOS),
    // so create the overlay synchronously — no dispatch_async delay.
    s_overlay = [[VirtualControlsOverlay alloc] initWithFrame:uiWindow.bounds];
    [uiWindow addSubview:s_overlay];
    TSLOG(@"overlay added to window");

    // NOTE: No automatic priming of SDL text input here.
    // Priming (SDL_StartTextInput/StopTextInput) blocks the main thread for
    // several seconds while iOS initializes the keyboard service, which freezes
    // video and kills audio. Instead, we prime lazily on the first KB tap.
}

void ios_controls_cleanup(void) {
    if (!s_overlay) return;

    if (SDL_IsTextInputActive()) {
        SDL_StopTextInput();
    }

    [s_overlay removeFromSuperview];
    s_overlay = nil;
}

#endif /* TARGET_IOS */
