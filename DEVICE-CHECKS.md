# Checks on your Mac and iPhone

The portable suite also runs with `bash Scripts/run-core-tests.sh` on Linux with Swift installed.

## Backup, timer and plan regressions

Use a spare installation and a disposable Files folder. Keep a separate export of anything you need.

- In Settings, turn on automatic backups and make a copy. Change the file in Files, keeping the same name. Tap **Back up now** with unchanged app data. Check that a separate backup appears and that the changed file stays intact.
- Restore a backup with a different version of a check-in photo. Check the photo and plan again after relaunch. Confirm that an older incomplete backup shows a missing-photo warning before replacement. A failed restore must leave the current journal and photos intact.
- Run Lunge duet as in step 2 below. Try pause, skip and restart around a boundary, then resume. Listen for overlapping cues with a four-second rest, the slowest recorded voice and a long move name. Try headphones and the Lock Screen controls. Check the current side and remaining time with VoiceOver.
- Check the journal, weekly goal and plan with a session just under 30 seconds and another of 30 seconds. For two identically named routines, only the recorded routine ID should get credit. Older sessions without an ID still count toward the goal but cannot distinguish two routines of the same name.

- With two adjacent five-second holds and no rest, tap **Hold 15 seconds longer** just as the first hold ends. A tap on the first hold must never extend the second. Try the final allowed extension near 15 minutes and check the button disappears at the limit.
- Back up and restore a completed planned routine with **Only on days I’ve planned** on. Rename the routine, then relaunch. Check the progress summary, tick and reminder wording. Try a starter flow without adding it and verify the library stays unchanged.

- In a saved move and in a flexibility check-in, replace an existing photo with an iCloud photo. Tap **Remove photo** while it loads. Check that the removed image stays gone and that the check-in date stays unchanged.

## Full device checks

Run **bash Scripts/check-on-mac.sh** in the unzipped folder for the model and timer tests followed by a simulator build. Swift syntax and project resources were checked during preparation. Xcode compilation and physical-device behaviour still need verification.

1. Install over the prior version using the same signing team and identifier. Verify the swan icon, app name, existing history, favourites, saved photos and previous settings. Existing routines should still switch sides after each move.
2. In Discover select Lunge duet. Set both moves to 5 seconds, preparation to 3 seconds, rest to 2 seconds and rounds to 2. Verify 57 seconds total, eight holds, seven rests and no trailing rest. Check the preview, voice, timer and next label for forward left, reverse left, forward right, reverse right in each round.
3. Change to By move. Confirm forward left, forward right, reverse left, reverse right. Test a single hold inserted between two groups, zero rest, skip, pause and resume.
4. Save a custom move with notes, a photo, a link and both sides. Reopen the app. Add it twice, change one copy and delete the library entry. The two routine entries should keep their own details.
5. Check a keyboard emoji, a symbol and the large card. Test large text and Reduce Motion. Open a routine with custom imagery and verify that personal images remain unmirrored.
6. Export routines and saved moves. Import on a separate test installation to avoid duplicate routines. Try the older Examples/Timer-Check.json as a compatibility check.
7. Check the quiet timer and optional background tone with the screen locked. Check headphone removal, call interruption, countdown sounds, reminders and journal completion on the physical device.

8. Check Cygne Élégant, Silky legs, My routines and long titles in the player, detail page, routine cards and journal. Look at accents, swashes and descenders at both default and enlarged text sizes.
9. Play Lunge duet with the recorded voice, at the slowest and fastest speeds. Rename a move and check that your iPhone’s voice says that one. Pause, skip and leave the app while it’s talking. Then turn off Recorded voice. With a Japanese system language, try automatic English and a selected English voice at two speeds. Check the preview and an active session.
10. Update over 2.9 with photos on a stretch and on a saved move. Both should still show, also after closing and opening the app. Back up everything, remove a photo and restore. Restore a 2.9 backup too.
11. Open a routine and choose a time under Fit my time. Compare the preview with the player’s rounds and hold times, finish the session and check the journal. The saved routine should be unchanged. Try 1 minute on a long routine and 120 minutes on a short one, with large text and VoiceOver.
12. Under Progress, check the practice calendar against the journal. Tap a practice day, an empty day and Show all entries, then change months. Delete a day’s only session while it is selected. Try a different first day of the week in iPhone Settings, large text, VoiceOver and a small iPhone.
13. Under Progress, track Front splits. Add left and right measurements with a decimal comma or point, an older photo from the library and an oversplit with Past zero. Check the dates, the change since the first, the chart and Then and now. Replace and remove a photo, then delete a check-in.
14. Make a full backup with flexibility photos, delete the track and restore. The photos should come back. Restore a backup from an earlier version too.
15. Plan two routines for today. Start one from the Routines page, stretch for 30 seconds and check that only that one is ticked. Delete a planned routine. Try a different first day of the week and large text.
16. During a hold, tap Hold 15 seconds longer twice, once while paused. Check the timer, the time left and the next cue. Lock the screen and check that the alerts come at the new times. The button is missing during rests and with Background tone on.
17. Turn on the daily reminder and Only on days I’ve planned. Change the plan and a routine’s name, and check that the reminder comes on the right day with the right names. Turn it off and check that none come.
18. Do the day’s planned routine before the reminder time. No reminder should come that day, and the one for the next planned day still should. Do the same without a plan.
19. Finish a routine four times. Its page should offer longer holds. Try both answers. Check Where you’ve stretched under Progress with large text.
