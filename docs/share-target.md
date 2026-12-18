# Sharing into Sabi Pipu

Sabi Pipu appears in the Android and iOS share sheets for text, links, photos, videos and documents. Recent chats also appear in the share sheet's people row. Tapping a person or group opens that chat with the shared content in the composer. Tapping the app icon opens **Send to**, where the user chooses a chat.

## How it works

```
Other app ──share──▶ Android: ShareReceiverActivity      iOS: ShareExtension
                       copies files to cache/              copies files to the App Group
                       shared_content/<id>/                container, SharedContent/<id>/,
                                                           then opens sabipipu://share
                     ▼                                     ▼
                     ShareInbox ──────────▶ ShareTargetService (MethodChannel + EventChannel)
                                            ▲ iOS: ShareTargetPlugin moves the share into
                                            │ tmp/shared_content/<id>/ when the app opens
                                            ▼
              incomingShareProvider ──▶ ShareTargetListener ──▶ the tapped chat, or "Send to"
                                                         └──▶ shareDraftProvider ──▶ composer
```

- **Channels:** `com.antigravitygroup.sabi_pipu_tms/share_target` handles `takePendingShares`, `publishContactShortcut`, `removeContactShortcut` and `removeAllContactShortcuts`. The `…/share_target/events` channel sends shares that arrive while the app runs.
- **Payload:** `{id, contactId?, text, files: [{path, name, mimeType, size}]}`.
- **Contact IDs:** the Android shortcut ID and the iOS conversation ID use `<workspaceId>:<conversationId>`. A chat in another workspace switches the active workspace before it opens.
- **Startup and resume:** shares that arrive before the app starts wait natively. Flutter collects them at startup and each time the app returns to the foreground. They open after sign-in, once the opening screens have closed and a workspace is active.
- **Missing chats:** if the tapped chat has been deleted, left, or belongs to a workspace the user can no longer access, the app removes its shortcut and opens **Send to**.
- **People row:** the live inbox offers its eight newest people, groups and channels. Task threads and blocked people are excluded. A sent message, or a `chat.message.created` realtime event, moves its chat up the list. Deleting or hiding a chat removes it. Signing in as a different account clears the list.
- **Local previews:** mock mode receives shares and fills preview chats with text only. Preview chats don't publish shortcuts because they have no server IDs.
- **Limits:** a message can carry 10 files. A share that has not been sent is deleted after one day. Leaving **Send to** deletes its copied files immediately.
- **Privacy:** shared content, names and avatars are not logged. Android accepts only `content://` URIs from other apps. It rejects `file://` URIs and URIs from this app's own providers, so another app can't use the share flow to read this app's private files.

## Files

| Area | Files |
|---|---|
| Dart service | [`lib/core/services/share_target_service.dart`](../lib/core/services/share_target_service.dart) |
| Share flow | [`lib/modules/share/`](../lib/modules/share/) contains `incoming_share.dart` (pending share and composer draft), `share_flow.dart` (destination and delivery), `share_target_listener.dart` (routing and share-link handling) and `share_target_screen.dart` (**Send to**) |
| Chat hooks | [`lib/modules/chat/application/chat_shortcuts.dart`](../lib/modules/chat/application/chat_shortcuts.dart) and `chat_shortcut_avatar.dart`, called from `chat_directory.dart`, `chat_thread.dart`, `chat_manage.dart` and `realtime.dart`. The composer prefill is in `presentation/widgets/live_thread.dart` and `presentation/conversation_screen.dart` |
| Android | `android/app/src/main/AndroidManifest.xml`, `res/xml/shortcuts.xml`, and `MainActivity.kt`, `ShareReceiverActivity.kt`, `SharedContentReader.kt`, `ShareInbox.kt`, `ContactShortcuts.kt` and `ShareTargetChannel.kt` under `kotlin/com/antigravitygroup/sabi_pipu_tms/`. `app/build.gradle.kts` adds `androidx.core:core-ktx` and `androidx.sharetarget:sharetarget` |
| iOS app | `ios/Runner/ShareTargetPlugin.swift`, `AppDelegate.swift` (registration), `Info.plist` (`sabipipu` URL scheme, `NSUserActivityTypes` = `INSendMessageIntent`) and `Runner.entitlements` |
| iOS extension | `ios/ShareExtension/ShareViewController.swift`, `Info.plist`, `ShareExtension.entitlements` and `ShareExtension.xcconfig`. The target is registered in `Runner.xcodeproj/project.pbxproj` |
| Tests | `test/core/services/share_target_service_test.dart`, `test/modules/chat/chat_shortcuts_test.dart`, `test/modules/share/` and `test/support/fake_share_target.dart` |

## iOS setup in Xcode and the developer portal

The Xcode project already contains the `ShareExtension` target. Its bundle ID is `com.antigravitygroup.sabi-pipu-tms.ShareExtension`, it uses team `8X35CUDDMD` and iOS 15.6, and it is embedded in the Runner app. Both targets use the App Group `group.com.antigravitygroup.sabi-pipu-tms`. Neither the project file nor the Swift code has been built on a Mac. Run the first build in Xcode.

1. **Install the iOS dependencies:** on a Mac, run `flutter pub get`, then `cd ios && pod install`. Open `ios/Runner.xcworkspace`.
2. **Check the target:** in the project navigator, confirm that the **ShareExtension** group and target exist. If Xcode rejects the project file, restore `project.pbxproj` with `git checkout ios/Runner.xcodeproj/project.pbxproj` and see [Adding the target by hand](#adding-the-target-by-hand).
3. **Register the App Group:** in Apple Developer → Identifiers → App Groups, create `group.com.antigravitygroup.sabi-pipu-tms` if it doesn't exist. With automatic signing, Xcode can create it when you complete the next step.
4. **Configure the Runner target:** open **Runner → Signing & Capabilities**. Keep **Automatically manage signing** on for team `8X35CUDDMD`. Make sure **App Groups** is listed and the group is checked. The entitlements file is `Runner/Runner.entitlements`.
5. **Configure the ShareExtension target:** open **ShareExtension → Signing & Capabilities**. Use the same team and automatic signing. Check the same App Group. Xcode registers the extension's App ID. For manual signing, create App IDs and provisioning profiles for both bundle IDs, each with the App Group enabled.
6. **Check the build phases:** in **Runner → Build Phases**, **Embed Foundation Extensions** must contain `ShareExtension.appex` and appear above **Run Script** and **Thin Binary**. This order prevents the Xcode 15+ "Cycle inside Runner" error.
7. **Build:** run `flutter build ios`, or select the Runner scheme in Xcode and run it on a device. The extension's version and build number come from `pubspec.yaml` through `ShareExtension.xcconfig`, so they always match the app's.
8. **Archive:** run **Product → Archive** and confirm that the archive contains `Sabi Pipu.app/PlugIns/ShareExtension.appex`. App Store Connect needs no extra setup.

### Adding the target by hand

Use these steps only if the project file has to be restored.

1. Choose **File → New → Target → Share Extension**. Name it `ShareExtension`, select Swift, and don't activate the scheme. If Xcode reports that the folder exists, rename `ios/ShareExtension` temporarily, create the target, then move the repository files back.
2. Delete the generated `MainInterface.storyboard`. Use the repository's `ShareViewController.swift`, `Info.plist` and `ShareExtension.entitlements`.
3. Configure the target's build settings:
   - **Deployment target:** iOS 15.6.
   - **Bundle identifier:** `com.antigravitygroup.sabi-pipu-tms.ShareExtension`.
   - **Info.plist file:** `ShareExtension/Info.plist`.
   - **Code-signing entitlements:** `ShareExtension/ShareExtension.entitlements`.
   - **Base configuration:** `ShareExtension/ShareExtension.xcconfig` for Debug, Release and Profile.
4. Add `Runner/ShareTargetPlugin.swift` to the Runner target. Set Runner's **Code Signing Entitlements** to `Runner/Runner.entitlements`.
5. Complete steps 3–8 above.

## Android setup

- **Build:** no manual steps are needed. `flutter build apk` or `flutter build appbundle` includes the share activity, the share targets and the dependencies.
- **Google Play:** sharing shortcuts need no Play Console declaration or extra permissions. R8 keeps `ChooserTargetServiceCompat` through the library's consumer rules.
- **Android 9 and older:** Direct Share uses `androidx.sharetarget`. **Android 10 and newer:** the system reads the sharing shortcuts directly. On Android 11 and newer, these are conversation shortcuts.
- **Inspection:** with `adb`, run `adb shell dumpsys shortcut com.antigravitygroup.sabi_pipu_tms` to see published shortcuts. `adb shell cmd shortcut reset-throttling com.antigravitygroup.sabi_pipu_tms` resets rate limits during testing.
- **Shares from adb:** `adb shell am start -a android.intent.action.SEND -t text/plain --es android.intent.extra.TEXT '…' -n com.antigravitygroup.sabi_pipu_tms/.ShareReceiverActivity` tests text shares. adb can't test file shares: on Android 14 the app gets no access to a MediaStore URI granted from the shell, and `am` can't send a list of URIs. Share files from Gallery or Files instead, and check the copies under `cache/shared_content/` with `adb shell run-as com.antigravitygroup.sabi_pipu_tms ls -R /data/data/com.antigravitygroup.sabi_pipu_tms/cache/shared_content`.

## Testing checklist

Use a live build with a test account that has at least three conversations: a direct message, a group and a channel. Repeat the checks with the app closed (cold start) and in the background (warm start). Use synthetic content, not private files.

### Android (Android 10+ device, and one Android 8 or 9 device if available)

1. **Text:** share a sentence from Notes or Keep. Choose **Sabi Pipu** in the sheet. Sign in or unlock if asked. **Send to** shows "Sharing text". Choose a chat. The composer contains the text, and **Send** posts it.
2. **Link:** share a page from Chrome. The composer contains the page title on one line and the link on the next.
3. **One image:** share a photo from Photos or Files. The composer shows one attachment with its original name and extension.
4. **Several images:** select 3 photos and share them. All 3 are attached. Then share 12 photos. The composer attaches 10 and shows the maximum-files message.
5. **Video:** share a video from Photos. It is attached, sent and plays in the thread.
6. **Documents:** share a PDF, a DOCX, an XLSX and a CSV from Files or Drive, one at a time. Each keeps its name and type and can be opened after sending.
7. **Mixed files:** share an image and a PDF from Files together. **Send to** lists both files.
8. **Leaving Send to:** go back from **Send to**. Nothing is sent. Sharing again works.
9. **People row:** send a message in two chats, then open the share sheet in another app. Both chats appear in the people row. A direct message shows the person's profile photo, or their initials when they have none; a group shows its initials. Tap one. The chat opens directly with the content in the composer, and no picker appears.
10. **Ranking:** have a teammate send you a message in a third chat while the app is open. That chat moves to the front of the people row.
11. **Removal:** delete or hide a chat from its menu. It leaves the people row. Then tap a stale shortcut for a chat that was deleted on another device. **Send to** opens, and the shortcut disappears.
12. **Launcher shortcut:** long-press the app icon and tap a chat. The chat opens.
13. **Account change:** sign out and sign in as another user. The people row is empty until that user sends messages.
14. **Locked app:** with biometric unlock on, share into the background app. The lock screen appears first. After unlocking, the share opens.
15. **Signed out:** sign out, then share. The share waits through sign-in, then opens **Send to**.

### iOS (iOS 16+ device; iOS 15.6 if available)

1. **Setup:** in the share sheet's app row, choose **More** and turn on **Sabi Pipu** if it isn't shown.
2. **Text and links:** share from Notes and Safari. The extension shows "Preparing to share…", Sabi Pipu opens, and the composer contains the text, or the page title and link.
3. **Images:** share 1, then 3 photos from Photos. All are attached. With 11 or more photos selected, Sabi Pipu isn't offered, because the limit is 10 (`NSExtensionActivationSupportsImageWithMaxCount`).
4. **Video:** share a video from Photos. It is attached and sends.
5. **Documents:** share a PDF, a Word file, an Excel file and a CSV from Files. Each keeps its name and extension. A CSV is attached as a file, not pasted as text.
6. **Screenshot editor:** take a screenshot, tap the thumbnail, then tap **Share** and choose **Sabi Pipu**. The image is attached as a JPEG.
7. **People row:** send messages in two chats, then open any share sheet. Both chats appear in the suggestions row with the app badge. Tap one. The chat opens directly. Suggestions can take a few minutes, or a restart, to appear the first time.
8. **Removal:** delete a chat. Its suggestion disappears. A stale suggestion opens **Send to**.
9. **Fallback:** if iOS doesn't open the app from the extension, the sheet says "Saved. Open Sabi Pipu…". Opening the app then shows the share.
10. **Account change:** sign out and sign in as another user. The previous suggestions are cleared.

### Automated tests

Run `./tool/check`. The share tests cover payload parsing, channel calls, deletion of copied files, cold-start and warm-start delivery, chat resolution and removal of chats that are gone, inbox ranking, removals, account changes, and the **Send to** screen with composer prefill. The tests also confirm that a `sabipipu://` link leaves navigation unchanged.

## Known limits

- The extension opens the app through the responder chain, a widely used workaround because iOS doesn't provide an API for this. If a future iOS version blocks it, the share remains saved and appears the next time the app opens.
- A direct message's share-sheet avatar is the other person's profile photo (`peer.photo` in the inbox), drawn in Dart into a 192px PNG. On Android the photo sits in the middle two thirds of the square, so the adaptive-icon mask shows all of it; iOS crops the whole square to a circle. Groups, channels, people without a photo, and photos that can't be fetched within 10 seconds use the chat's initials. The avatar is redrawn when a chat is republished after a new message, so a changed photo appears after the next message. `publishContactShortcut` also accepts an `https` photo URL or base64 image data.
- iOS share-sheet text in the extension uses `NSLocalizedString` with English values. Add translations with a `Localizable.strings` file in `ios/ShareExtension/` when needed.
