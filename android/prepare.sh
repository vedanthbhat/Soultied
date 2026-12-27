#!/bin/bash
# Brings the iPhone app's own screens over (they're the same files), except the few that only an iPhone can use:
# those have an Android version in swift/Android.
cd "$(dirname "$0")/swift" || exit 1
D=Sources/SoultiedApp; mkdir -p $D/Screens $D/Android
SKIP="SoultiedApp Cloud FacebookSDK Push SharePlay VoiceAway WidgetBridge WidgetGallery WidgetsPage RoomMusic GameMusic"
rm -f $D/Screens/*.swift
for f in ../../native/Soultied/*.swift; do n=$(basename $f .swift); case " $SKIP " in *" $n "*) ;; *) cp $f $D/Screens/;; esac; done
mv $D/Screens/Main.swift $D/Screens/MainScreen.swift   # (Swift takes a Main.swift for a program)
# (Apple's own frameworks: what they're used for is in swift/Android)
sed -i -E 's#^import (StoreKit|CoreText|CoreGraphics|Security|Combine|AVFoundation|AVKit|WebKit|MusicKit|WidgetKit|PhotosUI|Firebase[A-Za-z]*|GoogleSignIn|AuthenticationServices|CryptoKit|CoreLocation|ActivityKit|AppIntents|UserNotifications|GroupActivities|CallKit|Photos)\b.*#import UIKit // (\1)#' $D/Screens/*.swift
# (the launch options and the first screen, without the iPhone's own way of starting)
N=../../native/Soultied; H='import SwiftUI\nimport SoultiedCore\n'
(printf "$H"; sed -n '/^\/\/\/ Launch options/,$p' $N/SoultiedApp.swift) > $D/Screens/SoultiedApp.swift
sed -i 's/static let args = ProcessInfo.processInfo.arguments/nonisolated(unsafe) static var args = ProcessInfo.processInfo.arguments/' $D/Screens/SoultiedApp.swift
(printf "$H"; sed -n '/^\/\* -* the switches, in Us/,$p' $N/Push.swift) > $D/Screens/PushViews.swift
(printf "$H"; sed -n '/^\/\/\/ a tap on one of the widgets/,/^enum WidgetBridge/p' $N/WidgetBridge.swift | sed '$d') > $D/Screens/WidgetLink.swift
(printf "$H"; sed -n '/^struct TheirClock/,/^}/p;/^enum UsGlyphs/,/^}/p' ../../native/Shared/UsFaces.swift; echo 'enum WidgetShare {'; sed -n '/static func ago(/,/^    }/p' ../../native/Shared/WidgetShare.swift; echo '}') > $D/Screens/SharedBits.swift
# (Android has no pow for a Float)
sed -i -E 's/pow\(10, ([a-z]+)\.averagePower\(forChannel: 0\) \/ 20\)/pow(10.0, Double(\1.averagePower(forChannel: 0)) \/ 20)/' $D/Screens/VoiceViews.swift
# (the app's delegate is an iPhone's)
sed -i '/^\/\/\/ the app.s delegate: which ways/,/^\/\* -* the browser, in the screen/d' $D/Screens/StreamView.swift
sed -i -E 's/Bundle\.main\.url\(forResource: ([^,]+), withExtension: ([^)]+)\)/Files.came(\1, \2)/' $D/Screens/*.swift
# (what an Android phone calls things, and no home-screen widgets here yet)
sed -i -E 's/The App Store didn/Google Play didn/; s/the App Store/Google Play/g; s/Apple ID/Google account/g; s/on the iPhone, the website/on your phones, the website/; s/on this iPhone \(it needs iOS 17.1 or later\)/on this phone/; s/your iPhone’s Settings/your phone’s settings/' $D/Screens/{Plus,StreamView,PushViews}.swift
perl -0pi -e 's/\n *GridRow \{\n *tile\("Widgets".*?\n *\}(?=\n)//s' $D/Screens/UsView.swift
# (Plus isn't sold on Android yet, so only a place that has it says anything about it)
perl -0pi -e 's/(\n *)(Button\(place\.hasPlus \? "Your Soultied Plus plan"[^\n]*\n[^\n]*wide: true\)\))/$1if place.hasPlus { $2 }/' $D/Screens/UsView.swift
# (Our song plays from Apple Music, which an Android phone's app can't: it isn't offered here)
sed -i -E '/^                ourSong$/d' $D/Screens/RecordPlayer.swift
sed -i -E '/PlusFeature\(id: "song"/d; /^ *perk\(Icons.record, "Your song/d; /^ *compareRow\("Our song \(Apple Music\)"/d; s/ Our song from Apple Music,//; s/every game and escape room, Our song and the bolder/every game and escape room, and the bolder/; s/escape room, Our song, the bolder/escape room, the bolder/' $D/Screens/Plus.swift
# (most Android phones already have a Google account on them, so that one's first)
perl -0pi -e 's/( *SignInWithAppleButton\(\.continue\).*?\.background\(NotchedFrame\(notch: PX\)\.fill\(Color\.ink\)\)\n)\n( *Button \{\n *Task \{ await app\.signIn\(\.google\) \}.*?\.disabled\(app\.busy\)\n)/$2\n$1/s' $D/Screens/Onboarding.swift
# (on an iPhone, SwiftUI brings UIKit with it)
sed -i -E 's/^import SwiftUI$/import SwiftUI; import UIKit/' $D/Screens/*.swift
rm -f $D/Android/*.swift; cp Android/*.swift $D/Android/ 2>/dev/null
exit 0
