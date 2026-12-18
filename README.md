<p align="center">
  <img src="assets/banner.svg" alt="CtrlSee: everything you copy, one click away" width="100%">
</p>

<p align="center">
  <a href="https://chromewebstore.google.com/detail/ctrl-see/kabekcljkjjfklpcommkbnnpochlinjf"><img alt="Chrome Web Store" src="https://img.shields.io/badge/CHROME-GET%20IT%20ON%20THE%20STORE-191b18?style=for-the-badge&labelColor=fc6039"></a>
  <a href="#mac"><img alt="macOS 13+" src="https://img.shields.io/badge/MAC-MENU%20BAR%20APP-191b18?style=for-the-badge&labelColor=fc6039"></a>
  <img alt="Local only" src="https://img.shields.io/badge/DATA-STAYS%20ON%20YOUR%20DEVICE-191b18?style=for-the-badge&labelColor=e4e5dc">
</p>

I copy the same five things all day: an email address, a link, the one sentence I keep re-pasting. Then I copy something else and the first thing is gone. CtrlSee keeps all of it. Everything you copy gets saved, and the stuff you copy over and over floats to the top.

It started as a Chrome extension. Now there's a Mac app too, so it works outside the browser as well.

<br>

## Pick your flavor

<table>
<tr>
<td width="50%" valign="top">

### Mac app
Lives in your menu bar and catches every copy on your Mac, in any app. Text, images, files, SVGs, even Figma layers.

**[Jump to the Mac section &rarr;](#mac)**

</td>
<td width="50%" valign="top">

### Chrome extension
The original. Keeps your copy history in a popup, in the browser. Copy it back or delete it.

**[Get it on the Chrome Web Store &rarr;](https://chromewebstore.google.com/detail/ctrl-see/kabekcljkjjfklpcommkbnnpochlinjf)**

</td>
</tr>
</table>

<br>

<a id="mac"></a>

## Mac

<table>
<tr>
<td width="46%" valign="top">
<img src="assets/popup.svg" alt="Mockup of the CtrlSee popup showing frequent and recent clips" width="100%">
<sub>Illustration of the popup, drawn from the design.</sub>
</td>
<td valign="top">

**It's always listening.** Copy something and it's saved. Click the icon in the menu bar and click anything to put it back on your clipboard.

**It notices repeats.** Copy something three times and it moves into a *Frequent* section on its own. No pinning, no setup.

**It's not just text.**

- **Images** are saved with a thumbnail, and copying the same image twice counts as a repeat.
- **Files and videos** are saved as a reference with a preview. I don't duplicate your 2 GB screen recording, so the original has to stay where it is. If you move it, the row tells you.
- **SVGs** show up as a rendered preview.
- **Figma layers** are kept as-is, so they paste back into Figma exactly like you copied them.

**It's quick to scan.** Search everything, filter by type, pin what you want to keep. Timestamps count seconds for the first minute, then switch to minutes.

</td>
</tr>
</table>

### Privacy

Everything stays on your Mac in a single file only you can read. Nothing is uploaded, and there's no account.

- Copies from password managers (1Password, Bitwarden, KeePassXC, Keychain, Dashlane, LastPass) are ignored, and so is anything an app marks as concealed.
- Anything that looks like a secret is skipped: API keys, tokens, JWTs, private keys, credit card numbers.
- One honest limit: it can't read the text inside a screenshot, so a screenshot of a password would still get saved. You can delete it, or hit "Clear history" any time.

### Install

There's no download yet. Signing and notarizing the app needs a paid Apple Developer account, and until I set that up, macOS will complain about an app from the internet. For now you build it yourself, which takes about a minute.

You'll need macOS 13 or newer and Xcode (or just the Swift toolchain).

```bash
git clone https://github.com/zhangolivia7/CTRL-See.git
cd CTRL-See/mac
./build-app.sh
open build/CTRL-See.app
```

There's no Dock icon, so look for the CtrlSee mark in your menu bar. Tick **Launch at login** at the bottom of the popup if you want it running all the time.

<details>
<summary>Running the tests</summary>

```bash
cd mac
swift test
```

</details>

<br>

## Chrome

The original CtrlSee. It saves everything you copy in the browser, and you can copy it again or delete it from the popup.

**[Install it from the Chrome Web Store](https://chromewebstore.google.com/detail/ctrl-see/kabekcljkjjfklpcommkbnnpochlinjf)**

![CtrlSee Chrome extension](https://github.com/user-attachments/assets/db13c683-51c2-43d7-abab-32f90d2fd32f)

<details>
<summary>Prefer to load it manually?</summary>

1. Download this repo.
2. Go to `chrome://extensions/` and turn on **Developer mode**.
3. Click **Load unpacked** and pick the folder you downloaded.

The extension files sit at the top level of the repo. The Mac app lives in [`mac/`](mac).

</details>

<br>

## What's next

- A global hotkey to open the popup from anywhere
- Keeping formatting when you copy rich text
- Paste as plain text
- Cleaning tracking junk out of copied links
- Search by meaning, so "that flight confirmation" actually finds it

<br>

<p align="center">
  Made by <a href="https://github.com/zhangolivia7">Olivia Zhang</a>
</p>
