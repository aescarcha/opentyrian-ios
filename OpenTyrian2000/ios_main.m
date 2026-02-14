/*
 * OpenTyrian2000 iOS Entry Point
 *
 * This file provides the iOS-specific entry point that configures
 * the audio session and bootstraps SDL's iOS main loop.
 */

#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>

/* Prevent SDL from renaming our main() to SDL_main() */
#define SDL_MAIN_HANDLED
#include "SDL.h"

/* Declare the SDL_main function from opentyr.c */
extern int SDL_main(int argc, char *argv[]);

int main(int argc, char *argv[])
{
    @autoreleasepool {
        /* Configure audio session for game audio playback */
        NSError *error = nil;
        AVAudioSession *session = [AVAudioSession sharedInstance];

        /* Set category to Playback to allow audio in silent mode and background */
        [session setCategory:AVAudioSessionCategoryPlayback
                        mode:AVAudioSessionModeDefault
                     options:AVAudioSessionCategoryOptionMixWithOthers
                       error:&error];
        if (error) {
            NSLog(@"Failed to set audio session category: %@", error);
        }

        /* Activate the audio session */
        [session setActive:YES error:&error];
        if (error) {
            NSLog(@"Failed to activate audio session: %@", error);
        }

        /* Tell SDL we're handling main ourselves */
        SDL_SetMainReady();

        /* Let SDL handle the iOS application lifecycle and call SDL_main */
        return SDL_UIKitRunApp(argc, argv, SDL_main);
    }
}
