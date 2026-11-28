# OrangeTower Wallet

A native SwiftUI prototype for iPhone. It opens on Favorites with 17 sample items from the web simulator. Changes persist on the device, including item order, section membership, the default payment card, and simulated activity.

## Run in Xcode

1. Open `ios/WalletPrototype.xcodeproj` in Xcode 15 or newer.
2. Select the **WalletPrototype** scheme and an iPhone simulator running iOS 17 or later.
3. Choose **Product → Run** or press **⌘R**.

The simulator needs no signing setup. To run on a physical iPhone, select your team under the target’s **Signing & Capabilities** and use an available bundle identifier if Xcode requests one.

## Try the prototype

- Start a demo checkout from the wallet, choose a card and merchant, confirm, and simulate a reader tap. The card balance and activity update.
- Open Wallet Cash from Cards to send, request, or add sample money. Sample requests settle after four seconds, including on the next launch if you quit earlier.
- Open a key to try lock controls. In Passes, try a gym check-in, earn or redeem a coffee reward, or view a sample QR code. Present a demo ID from its detail screen.
- Use **Add** to create a demo card, key, pass, or ID. Item settings let you choose a color, assign sections, and remove items.
- Use the wallet menu to edit sections, choose the startup section, reorder items, change appearance, or reset the demo.

The app uses original card faces and the web simulator’s sample card catalog. Reader, payments, ID presentation, and key actions all run locally against demo data.

## Card transitions

Tapping a card lifts it out of the stack and carries it to the top of the screen, like the Wallet app. The same card view travels the whole way; nothing is pushed or presented.

- `WalletMotion.swift` holds every layout and motion constant (`WalletLayout`, `WalletMotion`) and `MotionTuning`, the live copy the debug inspector edits.
- `WalletTransitionCoordinator.swift` owns the transition state machine (`collapsed`, `expanding`, `expanded`, `interactiveDismissal`, `collapsing`), the selected card, the geometry captured at selection, and the progress values every view reads. Transitions advance on animation completion callbacks, so they can be interrupted and retargeted at any time.
- `WalletCardStack.swift` draws each card once, at full size, in a single `ZStack`. Later cards cover earlier ones; opening a card moves it up while the cards below slide off the bottom, so its hidden contents are revealed by occlusion rather than resizing.
- `WalletExpandedChrome.swift` adds the close, share and more controls and the details container under the expanded card.

Passes open in 420 ms and close in 560 ms; payment cards open in 340 ms and close in 430 ms. Swipe an open card down to dismiss it. With Reduce Motion on, cards crossfade instead of travelling.

### Debug tools

Debug builds add **Animation inspector** to the wallet menu: durations, spring bounce, blur, dim, card overlap, transaction delay, playback speed (0.25×–2×) and a frame-by-frame scrubber for the open card. Release builds compile it out.

Launching with `-WalletAutoplay` (optionally `-WalletSlowMotion`) runs a scripted open/close of a payment card and two passes, including an interrupted reopen, and prints `WALLET_TRANSITION` timing lines. CI uses this to record `wallet-transition-demo` videos on an iPhone simulator.
