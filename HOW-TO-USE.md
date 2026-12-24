# How to use Modo Estudo

**English** | [Português](COMO-USAR.md)

A guide for people studying with the app. To work on the code, see [AGENTS.md](AGENTS.md) (in Portuguese).

- [Install](#install)
- [First steps](#first-steps)
- [Language](#language)
- [A session from start to finish](#a-session-from-start-to-finish)
- [Apps open when focus starts](#apps-open-when-focus-starts)
- [Pause, unblock and cancel](#pause-unblock-and-cancel)
- [Espectro](#espectro)
- [Tasks, notes and history](#tasks-notes-and-history)
- [Notices on your iPhone](#notices-on-your-iphone)
- [Settings](#settings)
- [Close, quit and uninstall](#close-quit-and-uninstall)
- [Common problems](#common-problems)

## Install

1. On GitHub, click **Code**, then **Download ZIP**. Extract the folder.
2. Open PowerShell inside the extracted folder.
3. Build the program:
   ```powershell
   powershell -ExecutionPolicy Bypass -File Compilar.ps1
   ```
4. Install it:
   ```powershell
   powershell -ExecutionPolicy Bypass -File Instalar.ps1
   ```
5. Windows asks for administrator permission. Accept and wait for the message "Modo Estudo is installed and running."

**To update**, download the new version and repeat these steps outside a session. Your settings are kept.

## First steps

1. Open **Modo Estudo** from the desktop or the Start menu.
2. Choose whether the app can check the address of the open tab. Without this permission, a blocked site that was already open may keep working.
3. Open **Settings**, at the top of the window, and adjust:
   - **Schedule:** the app comes with an example, Monday to Friday at 08:00. Change it to your own days.
   - **Subjects:** name each one and, if you like, add the lesson link.
   - **Block list:** it starts empty. Click **Choose apps and sites**.
4. Click **Save**.

To study outside your schedule, use **Study now**: pick the subject and how many blocks you want to do.

## Language

The app works in English and Portuguese. There are two ways to switch:

- **At the top of the window:** click **EN** or **PT**. The button shows the language it switches to, and the change is immediate.
- **In Settings, Language:** choose one and click **Save**.

The language applies to the window, the notices and the icon near the clock. Switching doesn't stop the session. The names you gave to subjects, tasks and block list items stay as you wrote them, and Espectro always speaks English.

A new installation starts in Portuguese if Windows is in Portuguese, and in English otherwise. If you already used the app, it stays in Portuguese until you switch.

## A session from start to finish

1. **Notice:** minutes before, a notice in the center of the screen reminds you to study and asks what you want to finish.
2. **Focus:** the timer runs and your list is blocked.
3. **Break:** the list stays blocked, except for what you marked as "Free during breaks".
4. **Next block:** focus starts again on its own.
5. **End:** everything is unblocked. Write down what you learned, if you like, and click **Log session**. Only logged sessions count toward your streak.

The speaker icon at the top plays a background sound: rain, city at night, ocean waves or noise.

## Apps open when focus starts

Modo Estudo doesn't close an app with an open window without your OK. If something on your list is open:

- The timer **waits**, stopped at the full time, with the message "Focus starts when you close".
- **I'll save first** lets you save and close at your own pace. The notice comes back every 3 minutes.
- **OK to close** asks the app to close, like clicking its X. If it asks whether to save, answer as usual.
- Once everything is closed, focus starts with the full time.

**Careful:** some programs, such as certain games, close without asking anything. Save in them before clicking "OK to close". An app on the list with no window at all, only an icon near the clock, is closed after 20 seconds.

A blocked app that you try to open **during** the session closes right away: there is nothing to save yet.

## Pause, unblock and cancel

You are in charge. Anything that loosens the blocking only asks for a confirmation.

| I want | Do this | What happens |
|---|---|---|
| A moment | **Pause**, for 5, 15, 30 or 60 minutes | Everything is unblocked and the session ends later |
| To come back early | **Resume** | Blocking comes back |
| To use an item on the list | Open "items blocked" and click **Unblock** | Only that item is unblocked, until the end of the session |
| To stop for today | **Cancel session** | Everything is unblocked and the session doesn't count as done |
| To undo the cancellation | **Restore session** | The session continues, if it's still within its time |

## Espectro

The character who meditates in the corner of the screen while you study.

| When | What he does |
|---|---|
| You try to open something blocked | Comes to the center and attacks: "Go back to work!" |
| You use something on the list that you unblocked | Grumbles after 3 seconds and then every minute |
| A focus block ends | Celebrates: "Yes! HAHAHA!" |
| The break ends | Calls you back: "Back to work. Stay focused, Fella." |
| The session ends | Says "Finally, goodbye. HAHAHA..." and flies across the screen |

- **Click him** to open the app.
- **Right-click him** and he moves out of the way for 10 seconds.
- **Espectro's effects**, on the session screen, turns off the strike, hum and dash. His voice stays on.
- **Sounds and voice**, in Settings, turns everything off. The speech balloons still appear.

## Tasks, notes and history

- **Tasks:** up to three pending at a time. Check one to complete it.
- **For later:** remembered something in the middle of focus? Note it and go back to studying. During a session, **Ctrl + Alt + D** opens the note in any program.
- **Where did you stop:** in the break and at the end, note where you stopped. It shows up when that subject comes back.
- **History:** at the bottom of the window, shows your study days, notes and completed tasks.

## Notices on your iPhone

Optional, and off until you connect it. Your iPhone tells you when a session is near, even with the PC off.

**What you need:** iOS 16.4 or later, and your own copy of the delivery service, which is in the `celular` folder and runs on a [Cloudflare](https://www.cloudflare.com/) account. Each person uses their own service.

**Publish the service** (once, with [Node.js](https://nodejs.org/) installed). In the `celular` folder:

```powershell
npx wrangler deploy
```

It asks you to sign in to Cloudflare and shows the address of your service at the end.

**Connect:**

1. On the iPhone, open that address in Safari, tap **Share**, then **Add to Home Screen**.
2. Open **Modo Estudo** from the new icon, tap **Turn on notices** and allow notifications.
3. On the PC, open **Settings**, **Phone**, enter the address and the code shown on the iPhone, and click **Connect**. The code is valid for 1 hour.
4. The notice "PC connected" arrives on the iPhone.

**What you receive:**

- Before each scheduled session, with the time and the number of pending tasks.
- 5 minutes after the start, if there are pending tasks and nobody is using the PC.

The next two weeks are already scheduled, so notices arrive with the PC off. Changes made on the PC only reach the iPhone while the PC is on and online. **Study now** sends no notice, because you are already there.

**To stop**, use **Disconnect** on the PC or on the iPhone: what is stored in the service is deleted. **Quit**, in the icon near the clock, also stops the notices until you open the app again. Disconnect before uninstalling the app.

The page on the iPhone only asks for permission to notify. It can't see other apps, contacts, photos, location or settings, and it doesn't block anything on the phone.

## Settings

| Section | What you can change |
|---|---|
| Language | English or Portuguese |
| Schedule | Days, start time and the subject of each block, up to 8 a day |
| Days off | Dates without a session |
| Length | Focus and break from 1 minute up. The notice goes from 1 to 60 minutes before. A session can't run past midnight |
| Subjects | Name and lesson link |
| Block list | Apps and sites, and what is free during breaks |
| Espectro | Show, corner, size, voice and the volume of each sound, with a **Listen** button |
| Phone | Connect or disconnect the iPhone. It applies right away, without **Save** |
| Privacy | Browser permission, download your data, and delete your history or everything |

**Choose apps and sites** shows the most common distractions. If you click **Search**, the apps installed on your PC appear too. **Add manually** accepts any site, such as `example.com`, or a program name. Programs that are essential to Windows can't be blocked.

Sites are checked in Chrome, Edge, Firefox, Brave, Opera and Vivaldi.

## Close, quit and uninstall

- **Closing the window** stops nothing: the timer and blocking continue.
- **Quit completely:** right-click the icon near the clock, which may be among the hidden icons, and choose **Quit**. If a session is in progress, it is canceled. The app comes back when you open it or sign in to Windows again.
- **Uninstall:** in Windows Settings, open Installed apps, Modo Estudo, Uninstall. **This also deletes your tasks, history and settings.** To keep a copy, use **Download my data** first.

## Common problems

**The panel doesn't respond and everything is blocked.** Use the emergency exit, which cancels today's session and unblocks everything. In the project folder:

```powershell
powershell -ExecutionPolicy Bypass -File Liberar.ps1
```

**"The controls aren't responding."** They restart on their own within 5 minutes. If you quit the app from the icon, open it again.

**The timer doesn't move.** An app on your list is open, and its name is inside the circle. Close it or unblock it.

**A blocked site still opens.** In Settings, Privacy, see whether the app can check the address of the tab. If the browser asks whether you want to leave the page, the app waits 1 minute before trying again.

**Espectro makes no sound.** In Settings, Espectro, check **Sounds and voice** and the volumes.

**Espectro doesn't appear.** He is only on screen shortly before and during a session. Also check that **Show** is on.

**Notices don't arrive on the iPhone.** In Settings, Phone, see whether it says "Connected". On the iPhone, check Settings, Notifications, Modo Estudo, and whether a Focus is silencing it.

**Where is my data?** On your PC. If you connect the iPhone, an encrypted part goes through the service. See [PRIVACY.md](PRIVACY.md).
