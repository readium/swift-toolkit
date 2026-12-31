---
name: upgrade-readium
description: Upgrade the Readium Swift toolkit in an existing iOS app, following
  the official migration guide. Updates the dependency, adapts the code, migrates
  the user data (saved preferences, LCP database) and stops to ask before the
  important decisions. Use this skill whenever the user wants to upgrade, update,
  bump or migrate Readium or swift-toolkit, move from Readium 3 to 4, or fix build
  errors that appeared after a Readium update (e.g. "EPUBPreferencesEditor is
  unavailable", "EPUBPreferences does not conform to Codable"), even if they don't
  mention the migration guide.
compatibility: Requires macOS with Xcode, git, curl, Python 3 and internet access.
---

# Upgrade Readium

Upgrade the Readium Swift toolkit in the current app. The user may give a target version, for example `4.1`.

## Principles

- **Same behavior, smallest change.** The app must work like before, with the smallest diff. Don't redesign screens or refactor unrelated code. Add only the new features the user chose.
- **User data comes first.** A build error is easy to fix, but lost settings or LCP passphrases can't be recovered once the app is released.
- **The user decides.** Ask before anything that affects the user data or changes what the app offers.
- **Never commit.** Leave the changes in the working tree for the user to review.
- **Show the source.** When you explain a change, a question or a feature, link to the section of the documentation describing it. See [Links](#links).

## 1. Audit

Don't modify the project during this step.

### Find the versions

1. If the working tree has uncommitted changes, ask the user whether to continue.
2. Find how the app integrates Readium: Xcode project, `Package.swift`, project generator (XcodeGen, Tuist...), `Podfile`, `Cartfile`, git submodule or local package.
3. Find the **current version** in the lock file (`Package.resolved`, `Podfile.lock`, `Cartfile.resolved`) or the submodule. If the dependency was already bumped, for example in the uncommitted changes, take the version used before from the git history.
4. Find the **target version**. List the releases with `git ls-remote --tags https://github.com/readium/swift-toolkit.git`.
    - **Version given by the user:** use it without asking. A partial version means its latest release: `4.1` is the latest `4.1.x`. A branch or a commit is valid too, except with CocoaPods. If it doesn't exist, show the available versions and stop.
    - **No version given:** infer it, then **always ask the user to confirm it**, saying whether it is a stable release or a prerelease. Take the version the dependency was already bumped to, or the latest stable release, or the latest prerelease if there is no newer stable release.
    - **With CocoaPods**, the target must be a version number. If the user asks for a branch or a commit, tell them that CocoaPods requires a specific version of Readium, show the available versions and ask which one to use. Don't work around it, for example by copying the podspecs into the project.

**Stop if the current version is 2.x.** Tell the user to upgrade to 3.x first, with the "3.0.0" section of the migration guide. That upgrade needs its own database migration, for the HREFs and locators.

If the app uses a fork of Readium, ask the user how to proceed, as its changes must be ported to the new version.

### Read the documentation

Download these files to a temporary directory, outside the project. Use `curl` rather than a tool that summarizes web pages, because every detail counts.

- **Toolkit archive**, at the target tag, branch or commit: `https://codeload.github.com/readium/swift-toolkit/tar.gz/<TARGET>`. It holds the migration guide (`docs/Migration Guide.md`), the user guides (`docs/Guides`), the `CHANGELOG.md` and the source.
- **Upgrade notes**, always from `develop`, even for an older target. They are corrected after the releases, when problems are found in real upgrades, and the user gets the corrections without updating the `readium-swift` plugin: `https://raw.githubusercontent.com/readium/swift-toolkit/develop/skills/upgrade-readium/references/v4-notes.md`. If the download fails, use the copy in [references/v4-notes.md](references/v4-notes.md) and tell the user that it may be outdated.

Read in full all the sections of the guide newer than the current version, up to the target. The "Unreleased" section applies only when the target is a branch or a commit. If the current version is a prerelease that is no longer in the guide, use the whole section of its final release and skip the changes already made in the app.

### Read the notes

The notes complete the guide. Their labels tell how to use them:

- **Search:** what to look for in the app, when it's not obvious from the guide.
- **Silent:** a change that the compiler doesn't report.
- **Ask:** a decision for the user, with the recommended answer.
- **Prepare:** a change that can be made on the current version, before the upgrade.
- **VERSION**, alone or before another label, such as "3.5.0, Silent": the version that introduced the change. Skip the note if the current version is this one or newer, or if the target is older.
- **Before VERSION:** a problem fixed in this version. Skip the note if the target is this version or newer.
- **Corrects the guide:** the guide is wrong. Follow the note. If another note contradicts the guide, follow the guide and mention it in the report.

Under "By section of the guide", each title is the title of a section of the guide. Ignore the notes whose section you didn't read. A section without a note only needs the guide. If a section was renamed, the guide of an older target has its old title, given after "Previously:" in the note.

### Search the app

1. Check that the app builds before the upgrade, to not mistake an existing error for a consequence of the upgrade. If it doesn't, tell the user. Build outside the project, and keep the built app: it is needed to test the data migrations. First, look for build scripts that send files to a service, such as the debug symbols to a crash reporter, and skip them. Give this build to a subagent, in the background if possible, because its logs are long. Ask only for the result, the errors and the path of the built app. Continue the audit in the meantime, but wait for the result before the summary.
2. Compare the "Minimum Requirements" in the `README.md` of the target version with the iOS deployment target and the installed Xcode.
3. For each section, search the app for the APIs, strings and saved data it mentions. Include the app extensions, tests, localized strings and local packages.
4. Find where the app saves data coming from Readium: `UserDefaults`, database, files, Keychain. Follow the data from the Readium type to the storage, as it may be wrapped in a type of the app.
5. Read the "Added" entries of the changelog newer than the current version, and note the features that would be useful in this app.

### Links

Link to the target version, never to `develop`: `https://github.com/readium/swift-toolkit/blob/<TARGET>/docs/Guides/Getting%20Started.md#opening-a-publication-readiumstreamer`. If the target is a branch, use its current commit, so that the links keep working.

The anchor is the title of the section in lowercase, without punctuation, and with a hyphen for each space. Check in the archive that the file and the title exist. Without a relevant section, link to the entry of the version in `CHANGELOG.md`, or don't add a link.

## 2. Summary

Show a short summary to the user:

- the current and target versions,
- **What will change:** the sections that apply, each with a link, the files involved and what will change,
- **User data to migrate:** what it is and where it is stored,
- **What your users will notice.**

Leave out the sections that don't apply.

## 3. Interview

Ask all the questions before the first edit, because the answers depend on each other.

- Ask **one question at a time**, and wait for the answer.
- Explain in one or two sentences what it changes for the app or its users. Start with the concrete problem, for example "a page bookmarked before the update would no longer look bookmarked", not with the API.
- Give your recommendation, and a link to the documentation.

Follow this order:

### Migration

Ask the questions raised by the audit. The notes list them. Skip the ones that don't concern this app.

If a required change is refused, such as raising the deployment target, stop there.

### New features

Go over the features you noted during the audit. Keep the ones that would bring something to the users of this app. Leave out the ones that the app already has, or that work without any change.

First, list them all with one line each, and say that the user can skip all the remaining features at any time. Then, for each one, ask if they want it. Tell what it brings to the users, what must be added to the app, and give a link. If a feature needs a decision, such as where to put a new setting, ask it right after.

### Automated test

Ask if you should test the app and the data migrations in a simulator at the end, with a device interaction subagent. Recommend it. Say that it uses a new simulator, and doesn't touch the ones of the user.

If you have no tool to interact with a simulator, don't ask, and tell the user that they will have to test by hand.

### Next step

The work has up to three parts, in this order:

1. **Preparation:** what can already be changed on the current version, to make the upgrade itself smaller. The notes point it out with "Prepare".
2. **Readium:** upgrade the toolkit and migrate the data. It must still read the data in the old format, as users can skip an update of the app.
3. **New features:** the ones chosen by the user.

Finally, ask the user how to continue. Recommend the plan document, so that they can review the work before any change is made to the app.

- **Plan document:** follow [Plan document](#4-plan-document).
- **Changes now:** if the upgrade has several parts, ask if they should be split into one pull request each, or done in a single one. Then follow [Changes](#5-changes). With several pull requests, do the first one, then stop and report. Continue when the user has reviewed and committed it. Update the same report after each one.

## 4. Plan document

Write the plan in a Markdown file, where the project keeps its plans, or in `readium-<TARGET>-upgrade.md` at the root of the repository. Don't change anything else, then stop and ask the user to review it.

Someone else may implement the plan later, without this conversation. It must hold everything they need:

- the current and target versions, with the commit if the target is a branch,
- the decisions made by the user,
- what the users of the app will notice,
- the steps,
- the manual checks. See [To test](#to-test).

Split the parts listed in [Next step](#next-step) into steps that can be **reviewed independently**, with one step for each new feature. After each step, the app builds and works. For each one, give its goal, the files involved, the changes with their links, the silent changes to check, and how to verify it.

If the user chose the automated test, make it the last step. As it needs the version before the upgrade, tell how to build it.

When the user asks to implement the plan, follow [Changes](#5-changes) one step at a time. Create the report after the first step, and update it after each one.

## 5. Changes

Implement each step of the plan, or each pull request, in its own implementer subagent, one after the other. This keeps your context for the whole upgrade: the decisions, the questions and the report. If you can't start a subagent, make the changes yourself.

- Give it the step to implement, the decisions of the user, the current and target versions, the paths of the documentation you downloaded, and the instructions of this section and of [Read the notes](#read-the-notes).
- Tell it to never commit, and to stop and report to you when something needs a decision. Ask the user yourself, then send it the answer.
- Before it finishes, it must make sure that the app builds, that its tests pass, and that only the expected files changed.
- Ask for a short summary: what was changed and in which files, with the links for the report, and anything that failed, is unexpected or could not be verified.

To upgrade Readium:

1. Update the dependency where it is declared (e.g. `project.yml` rather than the generated Xcode project). Keep the type of requirement, such as "exact" or "up to next major". Then resolve the packages or install the pods.
2. Apply the sections of the guide and their notes, including the silent changes, then build. Repeat until the app builds.
3. Fix the new warnings caused by the upgrade. A cast that always fails is a bug, not a cosmetic issue.

When the documentation is not enough, read the source of the target version in the package checkout. Don't guess an API.

If you find something unexpected that affects the user data or the behavior of the app, stop and ask.

### Data migrations

- Save the new data successfully **before** deleting the old one.
- A migration must be safe to run twice, and after an interruption.
- If the old data can't be read, log the error and keep it. Don't crash and don't delete it.
- Run the migration before the data is used for the first time.
- If the app has a test target, add a test migrating a sample of the old data.

## 6. Silent changes

Some changes compile but break the app at runtime, for example a delegate method that Readium no longer calls. The guide and the notes point them out.

When the changes are done, give this check to a new subagent, which didn't implement them, because it's easy to miss your own mistakes. With several pull requests, do it at the end of each one that uses the new version of Readium. If you can't start a subagent, do the check yourself.

- Give it the current and target versions, the decisions of the user, the paths of the documentation, the instructions of [Read the notes](#read-the-notes), and how to get the full diff of the upgrade.
- Ask it to go through each section of the guide and each note that applies, and to check every silent change in the code of the app. It must not only read the diff, because a silent change is often in code that nobody touched.
- It must not change anything. Ask for a list of problems, with the file, the line and the section of the guide or the note.

Check each problem yourself, then give the real ones to an implementer subagent, which builds the app and runs its tests again.

## 7. Automated test

Skip this step if the user refused it.

Give the test to a device interaction subagent, with the path of the two built apps, the decisions, and the list of checks from [To test](#to-test). If you can't start a subagent, run the test yourself.

First, list the screens to capture for the report, because the old version must be captured before it is replaced:

- each change that the users will notice and that can be seen on screen,
- what must not change: a page of each supported format, and each theme.

Take the two screenshots of a pair in the same conditions: same device, publication, page and settings. Otherwise, the user can't tell what the upgrade changed.

1. Create a new simulator, to not alter the data of the user.
2. Install the version **before** the upgrade. Create data with it: change settings, add bookmarks, stop in the middle of a publication. Take the "before" screenshots.
3. Install the new version over it, without uninstalling, and check that the data is still there.
4. Open a publication of each supported format. Turn pages with a swipe, and with a tap on the edge if the app supports it. Change each setting, and look at the result. Take the "after" screenshots.
5. Test the new features, if any, with an "after" screenshot of each.
6. Compare the pairs yourself, and look for differences that you can't explain.
7. Delete the simulator, and keep the screenshots.

If something looks wrong, check if the version before the upgrade does the same. Fix the regressions, test them again and replace their screenshots.

Don't send test data to the services of the app, such as its analytics or its server. If you can't prevent it, ask the user first.

## 8. Report

Write the report as an HTML page named `readium-<TARGET>-upgrade.html`, next to the plan document, or where it would be if there is none. Keep the same page for the whole upgrade: if the work is split, update it after each part.

1. In your temporary directory, copy [assets/report.html](assets/report.html) and fill it in. Keep its style as it is, and don't add any external resource, because the page must stay readable offline and when it is sent to someone.
2. Put the screenshots next to it, then create the final page with [scripts/embed_images.py](scripts/embed_images.py). It embeds the images, to get a single file. Don't read the final page, as the images would fill your context. To update the report, edit your copy and run the script again. If your copy is gone, edit the final page with a script that doesn't print it.
3. Open the final page in the browser of the user.

If you have no screenshots, remove their sections and tell in the follow-up what was not checked on screen.

Keep the sections in this order:

- **Needs your attention:** what the user must decide or fix, such as a failed check.
- **Decisions:** the choices made by the user.
- **Changes:** what was changed, by section of the guide, with links.
- **What your users will notice:** one pair of screenshots for each change that can be seen.
- **Screens that should look the same:** the other pairs.
- **To test:** see below.
- **Follow-up:** what failed, was skipped or could not be verified, and what is left to do.

In your message, don't repeat the report. Only tell if the upgrade succeeded, what needs the attention of the user, and where the page is.

### To test

The user must know exactly what to do to be sure that the migration succeeded.

Write a numbered list that can be followed from top to bottom, on this app, with the real names of its screens and settings. For each check, give what to do and what they should see. Start with the data migrations:

1. Install the previous version of the app, and tell which data to create.
2. Install the new version over it, without uninstalling.
3. Check each piece of data.

Continue with the changed features, the silent changes, then the new features. Put the ones that need a real device in their own group. Don't tick the boxes: a tick means that a person did the check.

If a check failed in the automated test and you couldn't fix it, highlight it in red as shown in the template, and tell what happened.

If the app was tested automatically, mark each check that was not tested, as shown in the template, including the ones that need a real device. If only a part was not tested, mark the check too, and tell which part. The user will believe that an unmarked check passed, so leave it unmarked only if its expected result was seen in the new version. Don't sum up the results at the start of the section.

If there was no automated test, say it at the start of the section, and don't mark any check.

If the work is split, only list the checks that can already be done.
