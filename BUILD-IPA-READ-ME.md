# Make CygneElegant.ipa on your Mac

The ZIP contains the app source and a packaging script. **An IPA has not been compiled in this environment.** The script makes it using Xcode on your Mac, then SideStore or AltStore Classic signs it with your Apple Account.

## Steps

1. Install/open the full **Xcode** app and finish any first-launch component downloads. Keep the complete extracted project folder together.
2. In your currently installed stretching app, use **Settings → Export routines & moves** before switching installation methods. Keep the current app installed. Routine exports do not include your journal.
3. In Finder, open the extracted project folder and double-click **BUILD-IPA.command**.
4. If asked for a bundle identifier, enter the one you used for the existing app. You can find it in Xcode under **PetalStretch target → Signing & Capabilities → Bundle Identifier**. Pressing Return keeps this downloaded project's identifier, which may differ from your existing app.
5. Wait for the build to finish. Finder will reveal **IPA-Output/CygneElegant.ipa**.
6. AirDrop the IPA to your iPhone and save it in Files.
7. After setting up **SideStore**, connect its required LocalDevVPN and Wi-Fi, then use **My Apps → +** to choose the IPA. AltStore Classic also accepts IPA files in My Apps, with AltServer available for signing/installing.

The generated IPA is for a physical iPhone/iPad, not Simulator. It is unsigned and cannot be installed by tapping it directly in Files. No paid developer membership or Xcode signing team is needed for the unsigned build step; SideStore/AltStore handles signing afterward. Signing is still subject to the usual free-account limits.

## If double-click does not launch it

Open Terminal and type `bash ` (including the trailing space). Drag **BUILD-IPA.command** from Finder into Terminal, then press Return. This avoids depending on the executable permission surviving extraction. Do not turn off macOS security protections globally.

## If compilation fails

The script stops without producing a new IPA. The full log is saved at **IPA-Output/Build-IPA.log**. Send the first compiler error with its file and line, or the log itself. Also provide your Xcode version. A source-code correction may be needed because an Apple-platform build has not been run in the creation environment.

The script chooses a physical-device Release build, verifies its platform and executable, creates the standard `Payload/PetalStretch.app` layout, and checks the ZIP integrity before replacing the output IPA. It does not request Apple credentials, install an app or publish/upload your code.

## Refreshing versus app updates

Once installed through SideStore/AltStore, refreshing renews that same IPA's signing. You only need to generate/import another IPA when you want a changed version of the app. When switching from Xcode installation, keep the same Apple Account and bundle identifier where possible; signing tools can change identifiers, so existing local data is not guaranteed to transfer. Keep the routine export as your recovery copy.

## References

- [Apple: Xcode build settings](https://developer.apple.com/documentation/xcode/build-settings-reference)
- [SideStore setup requirements](https://docs.sidestore.io/docs/installation/prerequisites)
- [SideStore installation](https://docs.sidestore.io/docs/installation/install)
- [SideStore FAQ and app transfer](https://docs.sidestore.io/docs/faq)
- [AltStore Classic documentation](https://faq.altstore.io/altstore-classic/your-altstore)
