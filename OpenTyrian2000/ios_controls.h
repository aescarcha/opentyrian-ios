/*
 * iOS Virtual Controls Overlay
 *
 * Provides on-screen touch controls (joystick, buttons) for iOS,
 * injecting SDL events to emulate keyboard/mouse input.
 */
#ifndef IOS_CONTROLS_H
#define IOS_CONTROLS_H

#ifdef TARGET_IOS

#include "SDL.h"

void ios_controls_init(SDL_Window *window);
void ios_controls_cleanup(void);

#endif /* TARGET_IOS */

#endif /* IOS_CONTROLS_H */
