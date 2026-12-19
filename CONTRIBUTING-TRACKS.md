# ORA tracks: who touches what

This branch, `work/ora-1.0`, is the only place tracks meet. Each track works on
its own branch cut from this head. A track never merges into another track's
branch, and never into this one — the integration lane merges here, one track at
a time, after running analyze and the full suite.

## Files

A track owns the files it creates. Put your work under `lib/tracks/<track-id>/`
and your tests under `test/tracks/<track-id>_test.dart`, and name them so nobody
else has a reason to open them.

Shared files are not yours to edit. The only way into them is a seam:

| Shared file | Seam | How a track uses it |
|---|---|---|
| `lib/main.dart` | `_buildSettingsTab()` passes everything the settings screen needs | do not edit it; if you need a value from the dashboard, ask the integration lane to add it to the seam once |
| `lib/settings_page.dart` | `...oraSettingsRows(context)` after the changelog row | do not edit it; your row appears through the registry |
| `lib/tracks/track_registry.dart` | `const List<OraTrack> oraTracks` | the integration lane adds your one line here when your track is accepted |

If a track needs a route, a bottom-bar entry or a home-screen entry, that is the
same rule: the integration lane adds one line at the seam, your code lives in
your own file. A diff that edits another track's region is rejected without
discussion, even when it looks like a fix.

## Rules for every track

- Every user-visible string is Arabic. No English on a screen, no internal names
  (branch, track, file, class) anywhere a user can see them.
- Money goes through the shared formatter; never format a number yourself.
- No new packages without asking first.
- Never regenerate a golden locally. If a screenshot test fails, the baseline
  comes from CI's own golden-failures artifact, and the integration lane commits
  it.
- Add tests for what you add. The full suite has to be green, not just yours.
- `flutter analyze lib/` must have no errors and no warnings.
- One feature per commit, subject in Arabic or English, body saying why.

## Handing work over

Push your branch to the repository, or send a bundle plus a patch when you have
no credentials. Tell the integration lane: branch, head sha, what the track
does, and which files it created. The integration lane merges, runs the suite,
and reports back with the failing test names if it is red — a red track goes
back to its own track to fix, not to the integration lane.
