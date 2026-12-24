# Privacy

**English** | [Português](PRIVACIDADE.md)

Modo Estudo works on your computer. It has no account, ads or tracking, it only uses the internet if you connect your iPhone, and the author receives none of your data. This text follows the principles of the LGPD, Brazil's data protection law (Law 13,709/2018): purpose, necessity, transparency and security.

## What it stores

| Data | What for | Where | Until when |
|---|---|---|---|
| Schedule, subjects, days off, block list and preferences, including the language | Set up the sessions | `%ProgramData%\ModoEstudo\config.json` | Until you delete it |
| Pauses, cancellation and the plan for the day | Control the session | `%ProgramData%\ModoEstudo\controle.json` | Valid for one day and replaced the next time you use the app |
| Tasks, notes, history and where you stopped | Show them in the app | `%ProgramData%\ModoEstudo\dados.json` | Until you delete it |
| Programs closed by the blocking, with the time | Tell Espectro and find faults | `bloqueio.log`, in the app folder | Today only |
| Phone connection: address of the service, code and date | Send the notices | `%ProgramData%\ModoEstudo\celular.json`, with the code encrypted by Windows for your account | Until you disconnect |
| Volume and internal files of the window | Run WebView2 | `%LocalAppData%\ModoEstudo` | Until you uninstall |

Other standard accounts on the same PC can't read these files. Administrators can.

## What it only looks at, with your permission

- **Installed apps:** only when you click "Search". It reads the names from the Start menu, the Microsoft Store and the open programs. The list appears on screen and is not stored.
- **Address and title of the tab in use:** only during a session and only if you allow it. They are compared with your list and discarded. The page is not read. You can change your mind in Settings, Privacy.

During a session, it also checks the names of the open programs, to close the ones you blocked, and whether they have an open window, to ask you to save first. It doesn't read the content of any program.

## If you connect your iPhone

It is optional and starts off. The service that delivers the notices runs on your own Cloudflare account, not the author's.

| Who | What they receive |
|---|---|
| The service | The time of each notice in the next two weeks, encrypted packets all of the same size, the notification address Apple gave to your iPhone and the keys used to deliver |
| Apple | The encrypted notice, at delivery time |
| Your iPhone | The notice text: start time and number of pending tasks |

- **What never leaves the PC:** the text of tasks and notes, subjects, history and block list.
- **Who can read it:** only your iPhone. The keys come from the code shown on it, and the code is never sent to the service.
- **On the iPhone:** the page only asks for permission to notify. Your browser rules on that page forbid any contact with other addresses.
- **On the PC:** to know whether to send the second notice, the app checks how long the keyboard and mouse have been idle. It doesn't read what is typed, and stores nothing.
- **For how long:** delivered notices leave the service. Everything is deleted when you disconnect, 1 hour after an unfinished connection, or after 45 days without contact from the PC.
- As on any site, Cloudflare and Apple see the internet address (IP) of whoever connects. The service keeps no log of it.

## What you can do

In Settings, Privacy: see and change the permissions, download your data, and delete your history or everything. Removing the app with `Desinstalar.ps1` also deletes the data.

## Internet

Without the iPhone connected, the app sends nothing. The links of your subjects open in the browser, where each site's own policy applies. Microsoft's WebView2 may have [its own communication](https://learn.microsoft.com/microsoft-edge/webview2/concepts/data-privacy).
