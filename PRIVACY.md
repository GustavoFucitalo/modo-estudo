# Privacy

**English** | [Português](PRIVACIDADE.md)

Modo Estudo works only on your computer. It has no account, server, ads or tracking, and the author receives none of your data. This text follows the principles of the LGPD, Brazil's data protection law (Law 13,709/2018): purpose, necessity, transparency and security.

## What it stores

| Data | What for | Where | Until when |
|---|---|---|---|
| Schedule, subjects, days off, block list and preferences, including the language | Set up the sessions | `%ProgramData%\ModoEstudo\config.json` | Until you delete it |
| Pauses, cancellation and the plan for the day | Control the session | `%ProgramData%\ModoEstudo\controle.json` | Valid for one day and replaced the next time you use the app |
| Tasks, notes, history and where you stopped | Show them in the app | `%ProgramData%\ModoEstudo\dados.json` | Until you delete it |
| Programs closed by the blocking, with the time | Tell Espectro and find faults | `bloqueio.log`, in the app folder | Today only |
| Volume and internal files of the window | Run WebView2 | `%LocalAppData%\ModoEstudo` | Until you uninstall |

Other standard accounts on the same PC can't read these files. Administrators can.

## What it only looks at, with your permission

- **Installed apps:** only when you click "Search". It reads the names from the Start menu, the Microsoft Store and the open programs. The list appears on screen and is not stored.
- **Address and title of the tab in use:** only during a session and only if you allow it. They are compared with your list and discarded. The page is not read. You can change your mind in Settings, Privacy.

During a session, it also checks the names of the open programs, to close the ones you blocked, and whether they have an open window, to ask you to save first. It doesn't read the content of any program.

## What you can do

In Settings, Privacy: see and change the permissions, download your data, and delete your history or everything. Removing the app with `Desinstalar.ps1` also deletes the data.

## Internet

The app sends nothing. The links of your subjects open in the browser, where each site's own policy applies. Microsoft's WebView2 may have [its own communication](https://learn.microsoft.com/microsoft-edge/webview2/concepts/data-privacy).
