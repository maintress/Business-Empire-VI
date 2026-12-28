# Business Empire VI

**Beta 8 · Boardroom**  
GitHub [maintress](https://github.com/maintress) · Discord **deadtoday_10**

Manage businesses, hire directors, run deliveries and buy properties through the Vice Business phone app. This repository publishes the mod source for review.

## Beta 8
[Full install](Business-Empire-VI-Beta8-Full.zip) · [Previous Beta 7 source](Business-Empire-VI-Beta7-Source.zip)

Board meetings, careers, staff messages, regional share and annual reports. The full ZIP includes Phone Kit. Native texts require compatible VISE phone support and phone_comms. The built-in inbox also works without native texts. Back up your game and matching VISE data before updating. This build writes V8 saves. Offline checks passed, live gameplay remains unverified.

## Download the source

[Business-Empire-VI-Beta8-Source.zip](Business-Empire-VI-Beta8-Source.zip) contains the original folder layout, all seven mod scripts, the phone app, assets, credits and checksums. Extract the archive before using it. The standalone files below are identical copies for reading on GitHub.

| Area | Source |
| --- | --- |
| Startup, payments and phone events | [ViceBusiness.luau](ViceBusiness.luau) |
| Staff, properties, income and rivals | [vb01_economy.luau](vb01_economy.luau) |
| Save checks, transaction journal and recovery | [vb01_storage.luau](vb01_storage.luau) |
| Phone messages and diagnostics | [vb01_diagnostics.luau](vb01_diagnostics.luau) |
| Delivery state | [vb03_delivery.luau](vb03_delivery.luau) |
| Navigation and parcels | [vb03_nav.luau](vb03_nav.luau) · [vb03_prop.luau](vb03_prop.luau) |
| In-game app layout, CSS and JavaScript | [index.html](index.html) |

## Installation from source

1. Close the game and back up your game save and matching VISE data together.
2. Install compatible VISE, vise-luau, UI Kit, Phone Kit 0.3.0 and WebView2 separately. This source archive excludes native binaries.
3. Extract the source ZIP. Merge its scripts folder beside vodka.exe. Keep one copy of each script.
4. Launch a test save and open Vice Business. The archive includes a field guide and payment recovery instructions.

Keep the public repository’s flat inspection copies outside your game. Use the folder structure inside the ZIP for installation.
