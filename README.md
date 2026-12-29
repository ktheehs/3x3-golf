# 3x3 Golf

[Website](https://ktheehs.github.io/nine-card-blind-golf/) · [Privacy policy](https://ktheehs.github.io/nine-card-blind-golf/privacy/)

Offline SwiftUI card golf on iPhone and iPad for one player and 3–8 computer opponents. Open **3x3Golf.xcodeproj** in Xcode with the iOS 27.1 SDK or newer. Select the shared **3x3Golf** scheme and an iPhone or iPad simulator running iOS or iPadOS 18.7 or newer, then choose Run. For a physical device select your signing team and a unique bundle identifier. Gameplay works offline and requires no third-party packages.

The universal app requires iOS or iPadOS 18.7 or newer. iPad supports all four orientations and resizable windows. Wide windows place the board beside the opponents and draw piles. Tall or narrow windows stack the field, board and controls. Rotate or resize while holding a card to check that the card and turn remain in place.

iPhone supports portrait and both landscape orientations. On short, wide screens the board sits on the left. Swipe the opponent row on the right to inspect any player. It scrolls to the active opponent as turns change. On iPhone Duo running iOS 27.1 or later, the table uses the system’s active fold region. In a book fold the board and controls sit on opposite sides. In a tabletop fold the controls sit on the lower right. The **Duo · Fold transition** canvas preview lets you switch poses using illustrative fold dimensions. On a Duo or in Device Hub, switch among flat, book, and tabletop poses while holding a card. The card and turn should carry over.

## Playing

Tap New game, select the opponent count and difficulty, and optionally change individual levels. Tap a pile, then tap a slot or drag the held card onto it. Tap an opponent to inspect their public grid. The menu includes rules, settings and exit to home. Sound and haptics are optional. Animations follow Reduce Motion.

Nine holes use two standard shuffled decks with a rotating starter. All nine slots start hidden. Take a discard and use it, or draw stock and either swap any card or discard and flip a hidden card. After discarding with one hidden card left you may pass indefinitely. The first fully exposed grid gives each other player one final draw and action, then their remaining cards turn up automatically. Stock recycling keeps the top discard.

Kings are zero, aces one, jacks and queens ten. Other ranks score their number. Only equal ranks match. An adjacent vertical pair scores zero. If all three cards in a column match, the third card still scores its value. A matching two-by-two scores −10. Each card counts once, choosing the lowest available score. Shared winners tie for first. Statistics count outright wins. Local SwiftData holds the current game and completed scorecards. Replacing a live game and clearing history each require confirmation.

## Extra Hard opponents

Choose **Extra Hard** for the table or for individual opponents. It starts with Hard’s three highest-rated moves and keeps the option to reject a stock draw. It compares these moves on 12 possible deals, increasing to 24 from hole seven or during final turns. Each deal uses only public cards and the CPU’s held card.

The CPU simulates the rest of its turn, each opponent’s response and its next turn if the hole continues. It models Easy directly and uses Medium for other simulated decisions to keep turns short. It combines the projected score difference with Hard’s immediate assessment. Different seats take slightly different risks. From hole seven, players take more risks when behind and protect a lead when ahead. Close decisions can vary between games.

## iCloud Drive saves

In Xcode, select a team with iCloud access. Under Signing & Capabilities, enable iCloud Documents for the app ID and associate the container `iCloud.com.threexthreegolf.game` with the signing profile. Both builds must use the same container. If using a different container, update both identifier arrays in `3x3Golf.entitlements`. CloudKit is unused.

SwiftData saves each move locally. With iCloud Drive available, the app also writes JSON to the container's private `Saves-v1` folder. Each installation writes its own progress file after a short pause, on hole completion and when leaving the foreground. Each completed scorecard has its own file. Clearing history leaves a deletion marker for each known scorecard so an offline copy cannot restore it. Games completed independently on another device survive.

The app checks for changes on launch, foregrounding, returning home and dismissing a sheet. iOS controls transfer timing. If a save hasn't arrived, foreground the app again later. A revision counter per installation distinguishes an older save from independent moves. A conflict prompts the player to choose a game or defer. The time shown is informational. The local archive binds to the first available iCloud account and stays local if the account changes until the original account returns. UI tests bypass sync.

### Two-device check

1. Install over an existing save on one device. Verify the current hole, held card and history. Foreground a second device using the same Apple account and verify the same state after download.
2. Continue on the second device and return to the first. Check a delayed download cannot change a live table without a prompt.
3. Play different moves offline on both devices. Reconnect, choose a version, then verify both devices converge after foregrounding.
4. Finish a game and verify one scorecard appears on both devices. Clear history while one device is offline and verify the old scorecard stays deleted after reconnecting.
5. Disable iCloud Drive. Restart and verify local progress still saves and resumes.

## TestFlight build numbers

Use the integer shown in Settings under **Build** to identify the installed app. Xcode Cloud automatically assigns the next build number when it archives the app. There is no project-file bump for each TestFlight upload. The project’s build number of `1` is the default for local builds.

The Apple release version stays at `1.0` for this TestFlight series. Change the release version in Xcode and App Store Connect when preparing a new App Store version. If switching back to Xcode Cloud after a manual upload with a higher build number, set the next Cloud build number above the highest one already uploaded for this release.

## Verification

Run `swift test -c release` at the project root for the portable engine, layout, archive and AI tests. Open the project in Xcode and use Product → Test for the UI tests. They use an isolated SwiftData store. Run the rotation test on iPhone and full-screen iPad simulators. For window resizing, start with eight opponents and narrow the window while holding a card. Check that the same card can be placed, each opponent can be inspected, and the scorecard and results remain reachable.

Linux with Swift 6.2 ran 11 tests covering scores, moves, double-deck integrity, recycling, passes, final turns, archive round trips, hard square completion, and simulations for all supported counts and levels. Swift sources were syntax parsed and the project property list and scheme XML were validated. The Apple frameworks, signing, full app build, UI smoke test, SwiftData persistence on device, sound, VoiceOver and adaptive layouts still require Xcode or hardware validation.

A separate randomized run of 24 games with two seats per difficulty, rotating levels by seat, averaged 255.9, 145.1 and 141.7 points for Easy, Medium and Hard respectively. Firsts including ties were 0, 12 and 12. This is a sample, not a guarantee. Hard samples unseen ranks using public information. It estimates the next player's opportunities with a one-move heuristic and does not search the full game tree.
