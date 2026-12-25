# Installing Gentoo on the spare PC

This erases the disk you pick. Copy off anything you want to keep first.

You need 8 GB of RAM or more, internet, and two USB sticks: one of 8 GB or more, and any small one.

## Make the sticks (on Windows)

1. Write the Gentoo image to the big stick with Rufus or balenaEtcher. This wipes the stick.
   The image we tested is `livegui-amd64-20261220T170102Z.iso`.
2. Download the repo as a ZIP and extract it: https://github.com/danny19862025/gentoo-gui-installer/archive/refs/heads/main.zip
   Copy `start-gui-installer.sh` from its `gui-installer` folder to the top level of the small stick.

## Start the installer (on the spare PC)

3. Boot from the big stick. Pick the entry starting with `UEFI:`. If it won't start, turn off Secure Boot in the BIOS.
4. Get online with the network icon in the taskbar.
5. Plug in the small stick, open it in the file manager, and press F4 to get a terminal there. Then run:

       sudo bash start-gui-installer.sh

   It downloads and compiles the installer. It took about 20 minutes on our test PC.
   Then run `sudo swapoff -a`, or **Erase disk** may be missing later.
6. Open **Install Gentoo** from the application menu.

## Click through it

7. **Location** and **Keyboard**: check them, then Next.
8. **Select Stage**: open **Select Architecture** and pick **Live CD (unsafe)**, last in the list.
   The page must show "Selected: livecd" and "Status: LiveCD mode".
9. **Partitions**: check the disk name at the top, then choose **Erase disk** and **Swap (no Hibernate)**.
10. **Users**: your name and a password. Don't use `gentoo` as the login name, because that account gets deleted.
11. **Install**, then **Install Now**. If a welcome window pops up, close it.
12. When it says "All done", click **Done** and pull out both sticks as it restarts.

## Updating later

    sudo emaint sync -a
    sudo emerge -auD @world

Most guides say `-uDN`. Leave out the `N` here: it makes the PC compile some very big programs.
A few packages, including one kernel, still get compiled, so the first update can take a while.
