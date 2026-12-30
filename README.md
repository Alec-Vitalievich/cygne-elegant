![Cygne Élégant illustrated interface mockup](docs/preview.png)

# Cygne Élégant

**iPhone · iOS 17+ · SwiftUI · v2.11.0**

[Interactive preview](https://alec-vitalievich.github.io/cygne-elegant/) · [BariStore & updates](https://alec-vitalievich.github.io/cygne-elegant/#install) · [Download source ZIP](https://github.com/Alec-Vitalievich/cygne-elegant/archive/refs/heads/main.zip) · [Install](#install) · [User guide](GUIDE.md) · [Release notes](CHANGELOG.md)

Build a stretching routine from illustrated moves, then let the timer cue the next hold, rest or side. Choose how long to stay in each position and how to order the two sides.

## Try a routine

In **Discover**, select **Lunge duet** and tap **Add to my routines** for an editable copy. Preview one round with **By side** selected. You’ll see forward and reverse lunges on the left before moving to the right. Switch to **By move** to alternate sides after each exercise.

- **Build a library.** Start with 47 illustrated moves or save your own notes and photos for later routines.
- **Set the pace.** Choose preparation time, holds, transitions and rounds. Try the [22-second timer check](Examples/Timer-Check.json) to test the cues.
- **Try a flow.** Start one of ten starter flows straight away, or add it to change every detail.
- **Have one made for you.** Choose an area and a few minutes under **A flow for today**, and start.
- **Fit your time.** Pick the minutes you have and start a shorter or longer version. Your saved routine stays the same.
- **See your practice days.** Browse a month at a time under **Progress** and tap a day for its sessions.
- **Grow slowly.** After a few sessions, a routine offers slightly longer holds. **Progress** shows which parts of your body you’ve stretched.
- **Watch your flexibility.** Keep dated photos and measurements under **Progress** and compare then with now.
- **Plan your week.** Choose routines for each day and start today’s from the **Routines** page.
- **Record a session.** Keep a journal and export routines to share with a friend.

The illustrations are reminders. Follow the side labels and choose a comfortable range of motion.

## Install

**On iPhone** open the [installation page](https://alec-vitalievich.github.io/cygne-elegant/#install) in Safari. It shows when an IPA is available. Install from the BariStore source to receive new versions under **My Apps → Updates**. Back up before replacing a file installation. Reuse the original App ID and signing team.

**To build from source** you need a Mac with Xcode. The source on this branch and the packaged IPA can have different versions. For a quick trial, open **PetalStretch.xcodeproj**, choose an iPhone simulator and press **⌘R**.

1. Download and unzip the source, then open **PetalStretch.xcodeproj**.
2. Select **PetalStretch → Signing & Capabilities**, choose your team and set a unique bundle identifier.
3. Choose the **PetalStretch** scheme and your connected iPhone. Press **⌘R** and follow the signing and Developer Mode prompts.

**Prefer an IPA?** Run `bash BUILD-IPA.command` from the project folder on your Mac. Sign the resulting `IPA-Output/CygneElegant.ipa` with your sideloader.

## Privacy and backups

Routines, session history and flexibility photos are stored locally. **Settings → Back up everything** saves your routines, weekly plan, photos, flexibility check-ins, journal and settings to one file, ready to restore on another iPhone. **Settings → Automatic backups** saves the same file to a folder you choose when you leave the app, and keeps the last seven days. **Export routines & moves** leaves out the journal, check-ins, plan and settings, so use it for sharing. Review exports before sharing them. Opening linked content can contact external services. When updating, keep the installed app, signing team and bundle ID.

## Explore the project

Open **START-HERE.html** locally for an illustrated tour. Run `bash Scripts/run-core-tests.sh` for core checks. Test device features separately.

[IPA guide](BUILD-IPA-READ-ME.md) · [Device checks](DEVICE-CHECKS.md) · [Report a bug](https://github.com/Alec-Vitalievich/cygne-elegant/issues/new/choose) · [Usage rights](RIGHTS.md)


## Publishing updates

A push to main that raises the Xcode marketing version triggers the release workflow. Increase the build number too. Use the commit subject for public release notes. The workflow runs core tests, builds the unsigned device IPA, uploads a versioned GitHub Release and verifies the download before updating the BariStore feed. Existing versions are skipped. To retry after a fix, choose Actions → Publish to BariStore → Run workflow on main.
