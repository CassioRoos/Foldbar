# Security

**Supported version.** Fixes go into the [latest release](https://github.com/CassioRoos/Foldbar/releases/latest). Please check that you’re on it before reporting.

**Report a problem privately.** Open the repository’s **Security** tab and choose [**Report a vulnerability**](https://github.com/CassioRoos/Foldbar/security/advisories/new). Please don’t open a public issue for it. Tell me what you found, how to reproduce it and which Foldbar and macOS versions you used. Leave out personal backups and full logs. I work on Foldbar in my spare time, so a reply can take a few days.

**What’s in scope**

- A settings backup that does something you didn’t approve when you restore it.
- An Activity signal that runs an action, or shows text it shouldn’t.
- An update check that contacts another address or links anywhere except this repository.
- Touches, app names or other private data leaving your Mac or being written somewhere unexpected.
- Problems with the published downloads or the build and release scripts.

**Already known**

- Releases aren’t notarized yet, so macOS can’t confirm who made them.
- Any program running on your Mac can send Foldbar a “finished” or “failed” signal. It can’t include its own text or start an action.
- Problems in macOS itself belong with [Apple](https://support.apple.com/en-us/102549).

[Home](README.md) · [First code change](CONTRIBUTING.md)
