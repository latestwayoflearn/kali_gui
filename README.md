# kali_gui
# Kali Linux GUI in Termux (Termux:X11)

A simple automated script to install and launch **Kali Linux Graphical User Interface (GUI)** inside Termux on Android using **Termux:X11**—no root and no VNC required.

## Features
- One-command installation script
- Native GUI using **Termux:X11** (No VNC)
- Uses `proot-distro` for Kali Linux
- Simple launcher: after setup, just type `kali` in Termux to start the GUI
- Beginner-friendly and lightweight

## Requirements
- **Termux** (install from F-Droid or GitHub, NOT Play Store)
- **Termux:X11** app (install from GitHub Releases)
- At least **8 GB free storage**
- **4 GB+ RAM** recommended
- Stable internet connection

## Installation

Open Termux and run the following command:

```bash
wget -O kali_gui.sh https://raw.githubusercontent.com/latestwayoflearn/kali_gui/main/kali_gui.sh && chmod +x kali_gui.sh && ./kali_gui.sh
