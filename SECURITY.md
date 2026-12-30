# Local files, privacy and security

## Using the app

PetaMinda has no accounts, analytics, update client, network entitlements or sync service. The first build uses GitHub to resolve the pinned ZIPFoundation dependency. The app runs locally. It uses the [macOS App Sandbox](https://developer.apple.com/documentation/security/app-sandbox). See its [privacy manifest](PetaMinda/PrivacyInfo.xcprivacy) and the signed-bundle checks in [release_check.py](script/release_check.py).

* **Documents.** Open a map or folder you choose. macOS can retain permission using [security-scoped bookmarks](https://developer.apple.com/documentation/security/accessing-files-from-the-macos-app-sandbox). Use a local folder for private work. Your storage provider or the operating system can synchronize files separately. An import creates an editable copy. Keep the original and back up your library separately.
* **Library.** Examples come from the app. Templates, images, snippets, themes and other personal library data live in local Application Support. Favorite and trash states, preferences and recent-file lists can persist between launches. A protected library item can still have a visible name and description.
* **Media.** Recording a note or narration can request [microphone access](https://support.apple.com/guide/mac-help/control-access-to-the-microphone-on-mac-mchla1b1e1fe/mac). Declining leaves editing available. A map can contain audio, images, notes, comments and attachments. Check them before sharing the file.
* **Handoffs.** Opening a link, composing an email, opening a file in another app or printing is an explicit action. Your browser, email client, other apps or printer can connect to a network. Check destinations and linked files before proceeding. An offline web export can also contain links.
* **Protection.** Set a password on a native map and save to protect the current copy. Keep the password separately. There is no password recovery service. A protected map may have older unprotected versions. The filename, exported copies, original imports, clipboard, print jobs and separate linked files can remain visible. Locking the document does not remove those copies. Check the protection option on every travel pack.

## Building and updating

Use a reviewed source snapshot and run the [verification steps](README.md#development). Builds are locally signed. No Developer ID installer or notarized binary is distributed here. Only build code you trust. Keep macOS safeguards enabled. For the native document version change, read the [upgrade note](CHANGELOG.md) before editing older maps.

## Reporting a concern

Use a current build from the public main branch. If **Report a vulnerability** appears under the repository’s Security tab, follow [GitHub’s private reporting instructions](https://docs.github.com/en/code-security/how-tos/report-and-fix-vulnerabilities/report-privately). If unavailable, open an issue asking the maintainer for a private contact. Leave the details out of the public issue.

In private, include the source revision, macOS version, general impact and a minimal reproduction using synthetic data. Never send a password or private document. Remove file paths, user names, embedded attachments and other personal details from logs. Do not post third-party software or extracted examples, screenshots containing other people’s data, or locally generated comparison reports.
