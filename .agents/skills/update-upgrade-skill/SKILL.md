---
name: update-upgrade-skill
description: Update the notes of the `upgrade-readium` skill after the migration
  guide or the changelog changed. Use this skill when preparing a release, after
  editing `docs/Migration Guide.md`, or whenever the user asks to sync, review or
  update the upgrade skill or its notes.
metadata:
  internal: true
---

# Update the upgrade-readium skill

App developers run the `upgrade-readium` skill (`skills/upgrade-readium/`) to upgrade Readium in their app. It reads two documents:

- `docs/Migration Guide.md`, at the version the app upgrades to. It holds everything a developer needs to upgrade by hand.
- `references/v4-notes.md`, always from `develop`, so that a problem found after a release can be fixed for everyone, without a new release and without having to update the `readium-swift` plugin. It holds what only helps an agent: what to search for, when to ask the user, and which changes the compiler doesn't report.

Your job is to keep the notes aligned with the guide and the changelog. The `upgrade-readium` skill only reads the "Added" entries of the changelog, to suggest new features. Any other entry that matters for an upgrade must be in the guide or in the notes.

> [!IMPORTANT]
> The notes are live as soon as they are merged in `develop`, including for the versions already released. Agents apply them in other people's apps, so review them like code.

## Process

### 1. Find what changed

The first line of `v4-notes.md` gives the commit of the last review. Show the changes of the guide and the changelog since then, including the uncommitted ones:

```sh
git diff <commit> -- "docs/Migration Guide.md" CHANGELOG.md
```

### 2. Sort the sections

For each new or changed section, check the toolkit source, as the guide may be incomplete. Then choose one:

- **No note:** the guide is enough. This is the most common case, for example when the compiler reports the change and the fix is mechanical.
- **Add or change a note**, when:
    - the app still compiles without the change, but breaks at runtime,
    - the user must take a decision, for example about their data or a feature of their app,
    - the affected code is hard to find from the guide alone,
    - agents are likely to get it wrong, for example after a failed test of the skill.
- **Fix the guide:** a developer upgrading by hand would miss something. Don't hide it in a note. If the guide of a released version is wrong, also add a note starting with "**Corrects the guide:**", because agents read the guide of their target version, and follow it when a note without this label contradicts it. If the guide of a released version misses a change that can break an app, also add it under "Not in the guide", because agents ignore the notes whose section is not in the guide of their target.

Then do the same for the entries of the changelog that are not in the guide. Skip the "Added" ones. Most of the others need nothing. Look for:

- a behavior that changes without any build error,
- a change that the users of the app will notice,
- a fix that could clash with a workaround in the app.

If the developer must change their code, add it to the guide. Otherwise, add it to the "From the changelog" note, starting with the version that introduced it.

### 3. Check the existing notes

- Under "By section of the guide", the title of each note is still the title of a section of the guide. If the section was renamed, rename the note. If the old title was already released, add it under the new one, as "Previously: Old title", because the notes are also used with the guide of the older versions. Remove the note only if the section is gone.
- Each title is used only once in the guide, so that a note matches a single section. If a new section has the title of an older one, make the new title more specific in the guide.
- Keep the notes of the old sections: they are still used to upgrade from old versions.
- The APIs mentioned in the notes exist in `Sources/`. The removed ones exist in the tag of the last version which had them.
- Under "Not in the guide", each note tells which versions it concerns, because the skill also upgrades from 3.x to 3.x.
- A note is still true for the versions already released. If it isn't, say in the note which versions it concerns.
- When a bug described in a note is fixed, don't remove the note, because apps can still upgrade to the versions with the bug. Start it with "**Before VERSION:**" instead, with the first version that has the fix.

### 4. Propose the changes

Show the user the list of sections and changelog entries with your choice and a short reason for each. Wait for their approval, then:

1. Edit the notes, and the guide if needed.
2. Replace the commit on the first line of the notes with the last commit of `develop` which changed the guide or the changelog:
    ```sh
    git log -1 --format=%h develop -- "docs/Migration Guide.md" CHANGELOG.md
    ```
3. Run `claude plugin validate ./skills`, if available.

Edit the `SKILL.md` of `upgrade-readium` only when the workflow itself must change. Developers have to update their copy of the skill to get it, unlike the notes.

## Format of a note

Under the exact title of the section, write a list of short instructions. Start them with a label when one applies. The labels are explained in "Read the notes" in the `SKILL.md` of `upgrade-readium`. Don't create a new one, because the copies of the skill already installed wouldn't know it.

- For a **Silent** change, tell how to find it in the app.
- For an **Ask**, give the question, when to ask it, and the recommended answer.

Use plain and direct sentences. Don't repeat the guide. A note longer than the section it completes is a sign that the guide needs work.
