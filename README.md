<div align="center">

# 🖥️➡️🖥️ Network PC Setup — One Script, Many PCs

**Set up a whole room of Windows PCs from one machine. Plus a plain-English guide to true "turn it on and it builds itself" zero-touch deployment.**

<img src="https://img.shields.io/badge/PowerShell-5391FE?style=flat&logo=powershell&logoColor=white" alt="PowerShell" />
<img src="https://img.shields.io/badge/Windows-10%20%26%2011-0078D6?style=flat&logo=windows&logoColor=white" alt="Windows 10 & 11" />
<img src="https://img.shields.io/badge/Use-Authorised%20IT%20only-important?style=flat" alt="Authorised IT only" />

</div>

---

Ever wished you could set up a dozen PCs without going round them one by one? This repo has **two levels**, depending on how hands-off you want to go. 🙂

- **Level A** — the PCs already have Windows. Run **one script** from your machine and it sets them *all* up over the network. **Ready to use here.**
- **Level B** — a brand-new, blank PC that **installs Windows and everything itself** when you turn it on. That needs proper deployment kit — the plain-English guide is below.

---

## 🟢 Level A — `Setup-FleetPCs.ps1` (ready to use)

Run it from one PC. For every target PC on the network it can:
- 📦 **install apps** (from `apps.txt`, using winget)
- 🧹 **remove common bloatware**
- ⚙️ **apply sensible settings** (power plan)
- ⬆️ **start Windows Update**
- 📄 **report back** what worked (saved to a CSV log)

### Safe by design
- Shows you the list and **asks you to confirm before doing anything**
- **Skips PCs that are offline**
- `-WhatIfOnly` does a **dry run that changes nothing**
- Writes a **results log** you can read afterwards

### Before you start (one-time)
PowerShell Remoting (**WinRM**) must be on for the script to reach the PCs.
- In a **domain**, this is usually already on via Group Policy.
- If not, on each target PC (as admin): `Enable-PSRemoting -Force`
- You'll also need an **admin account** that works on those PCs.

### How to run
```powershell
# 1) Dry run first (recommended) - shows what WOULD happen, changes nothing:
.\Setup-FleetPCs.ps1 -ComputerListFile .\computers.txt -WhatIfOnly

# 2) For real, from a list of PC names:
.\Setup-FleetPCs.ps1 -ComputerListFile .\computers.txt

# Or pull every enabled PC straight from Active Directory:
.\Setup-FleetPCs.ps1 -UseAD
```

### The two list files
- **`computers.txt`** — one PC name or IP per line (ignored if you use `-UseAD`).
- **`apps.txt`** — one winget **App ID** per line. Find IDs with `winget search <name>`.

> 💡 **Good to know:** winget behaves differently when run remotely as the system account. The script resolves winget's real path to help, but if an app won't install remotely, it's usually this. Test on **one PC first**.

### Handy switches
| Switch | What it does |
|---|---|
| `-WhatIfOnly` | Dry run — reports what it *would* do, changes nothing |
| `-UseAD` | Get the PC list from Active Directory |
| `-SkipApps` | Don't install apps |
| `-SkipBloatware` | Don't remove bloatware |
| `-SkipWindowsUpdate` | Don't start Windows Update |

---

## 🔵 Level B — true "turn it on and it builds itself" (guide)

This is **bare-metal zero-touch**: a blank PC boots, installs Windows, joins your network and sets itself up — no USB stick, no clicking. You can't do this with a single script; you need one of these setups. Here's the plain-English version so you can pick.

### Option 1: Windows Autopilot (cloud) ☁️ — best for modern/remote setups
- **What it is:** you register the PCs' IDs with Microsoft. When a new PC is switched on and goes online, it pulls its setup from the cloud (Microsoft Intune) automatically.
- **You need:** Microsoft 365 / Intune licensing, and an Azure/Entra tenant.
- **Great when:** staff are remote, or you want to ship a PC straight to someone and have it configure itself on first boot.
- **Rough steps:** get the device's hardware ID (hash) → upload to Intune Autopilot → assign a profile (apps, settings, security) → user turns it on and signs in → it builds itself.

### Option 2: MDT + WDS (on-prem PXE) 🏢 — best for a workshop/office
- **What it is:** a **deployment server** on your network. A blank PC is set to **boot from the network (PXE)**, connects to the server, and installs a ready-made Windows image with drivers, apps and settings baked in.
- **You need:** a Windows server running **WDS** (Windows Deployment Services) + **MDT** (Microsoft Deployment Toolkit), and DHCP set to allow PXE boot.
- **Great when:** you image lots of PCs in one place (a workshop, a school, an office rollout).
- **Rough steps:** install WDS + MDT → build a "task sequence" (Windows + drivers + apps) → enable PXE boot on the PC's BIOS → turn it on → pick the image → walk away.

### Which should you choose?
| | Autopilot (cloud) | MDT/WDS (on-prem) |
|---|---|---|
| Best for | Remote / modern | Bench / bulk imaging |
| Needs a server | No (cloud) | Yes |
| Needs licensing | Yes (Intune) | No |
| Ship-to-user ready | ✅ | ❌ |
| One-off blank PC on the bench | okay | ✅ |

> 🧭 **Rule of thumb:** cloud-first business → **Autopilot**. A workshop imaging lots of machines → **MDT/WDS**. Just a handful of already-running PCs → you don't need either, use **Level A** above.

---

## 🆘 Want a hand?
Setting up zero-touch deployment pays for itself fast if you build or refresh a lot of PCs. Happy to point you in the right direction. 🙂

---

<div align="center">

### ⭐ Found this useful?
A quick **star** helps other IT folk find it too. 🙏
Part of [Simon's free IT tools](https://github.com/Simonsk19-maker) · [smashitit.co.uk](https://smashitit.co.uk)

*For authorised IT use on networks and devices you manage.*

</div>
