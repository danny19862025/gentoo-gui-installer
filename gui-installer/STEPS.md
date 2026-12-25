# Installing Gentoo on the spare PC

This erases the disk you pick. Copy off anything you want to keep first.

You need 8 GB of RAM or more, internet, and a USB stick of 8 GB or more.

## Make the stick (on Windows)

1. Download the newest LiveGUI ISO from https://distfiles.gentoo.org/releases/amd64/autobuilds/current-livegui-amd64/
   Write it to the stick with Rufus in DD Image mode. This wipes the stick.
   The image we tested is `livegui-amd64-20261220T170102Z.iso`.

## Start the installer (on the spare PC)

2. Boot from the stick. Pick the entry starting with `UEFI:`. If it won't start, turn off Secure Boot in the BIOS.
3. Get online with the network icon in the taskbar.
4. Open Konsole and run:

       mkdir -p ~/Downloads
       curl -fL -o ~/Downloads/start-gui-installer.sh https://raw.githubusercontent.com/danny19862025/gentoo-gui-installer/main/gui-installer/start-gui-installer.sh
       sudo bash ~/Downloads/start-gui-installer.sh

   It downloads and compiles the installer. It took about 20 minutes on our test PC.
   Then run `sudo swapoff -a`, or **Erase disk** may be missing later.
5. Open **Install Gentoo** from the application menu.

## Click through it

6. **Location** and **Keyboard**: check them, then Next.
7. **Select Stage**: open **Select Architecture** and pick **Live CD (unsafe)**, last in the list.
   The page must show "Selected: livecd" and "Status: LiveCD mode".
8. **Partitions**: check the disk name at the top, then choose **Erase disk** and **Swap (no Hibernate)**.
9. **Users**: your name and a password. Don't use `gentoo` as the login name, because that account gets deleted.
10. **Install**, then **Install Now**. If a welcome window pops up, close it.
11. When it says "All done", click **Done** and pull out the stick as it restarts.

## Updating later

    sudo emaint sync -a
    sudo emerge -auD @world

Most guides say `-uDN`. Leave out the `N` here: it makes the PC compile some very big programs.
A few packages, including one kernel, still get compiled, so the first update can take a while.
