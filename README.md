# Gentoo GUI Installer

Install Gentoo with a graphical installer, straight from the official LiveGUI USB.

**Website: [danny19862025.github.io/gentoo-gui-installer](https://danny19862025.github.io/gentoo-gui-installer/)**, the same guide with pictures, copy buttons and a checklist.

The LiveGUI USB boots into KDE Plasma but has no installer. This script adds [Calamares](https://calamares.io), using Gentoo's own packages, so you can install from that system by clicking through a few pages.

> [!WARNING]
> The installer **erases the disk you choose**. Back up anything you want to keep first.
> The script itself doesn't change your disks. Erasing starts when you click **Install Now**.

This is an unofficial project and is not affiliated with Gentoo.

**Status:** a working install has not been confirmed yet. See [Test results](#test-results).

## You need

- A 64-bit Intel or AMD PC that boots in UEFI mode
- 8 GB of RAM or more
- An internet connection
- A USB stick with the [Gentoo LiveGUI image](https://www.gentoo.org/downloads/) (amd64)
- A second USB stick to carry the script

## Part 1: Make the USB stick (on another PC)

1. Download the LiveGUI (amd64) ISO from [gentoo.org](https://www.gentoo.org/downloads/).
2. Write it to the USB stick. **This erases the stick.**

   - **Windows:** use Rufus in **DD Image** mode. Click **Cancel** if Windows offers to format the stick afterwards.
   - **Linux:** find the stick first:

     ```bash
     lsblk -o NAME,SIZE,TRAN,MODEL
     ```

     Then write to it, replacing `sdX` with its name. **The wrong name erases the wrong disk.**

     ```bash
     sudo dd if=~/Downloads/YOUR-ISO-NAME.iso of=/dev/sdX bs=4M conv=fsync,nocreat status=progress
     ```

3. Download this repo and copy the script onto a second USB stick.

   - **Windows, or no git:** [download the ZIP](https://github.com/danny19862025/gentoo-gui-installer/archive/refs/heads/main.zip) and extract it. You can also click **Code > Download ZIP** at the top of the GitHub page.
   - **With git:**

     ```bash
     git clone https://github.com/danny19862025/gentoo-gui-installer.git
     ```

   Open the `gui-installer` folder inside the download and copy `start-gui-installer.sh` onto the stick. Put it at the top level of the stick, not inside a folder, or the copy command in step 8 won't find it.

## Part 2: Boot the Gentoo USB stick

4. Turn off Secure Boot in the BIOS. Then open the boot menu and pick the stick's `UEFI:` entry. The boot menu key was F8 on our ASUS PC; other brands use different keys.
5. Connect to Wi-Fi or plug in a cable, then open Konsole.

## Part 3: Terminal commands

6. Check that you booted in UEFI mode. This should list files:

   ```bash
   ls /sys/firmware/efi
   ```

7. Check the internet connection. Look for `0% packet loss`:

   ```bash
   ping -c 3 gentoo.org
   ```

8. Open the second USB stick in the file manager, then copy the script:

   ```bash
   mkdir -p ~/Downloads
   cp /run/media/$USER/*/start-gui-installer.sh ~/Downloads/
   ```

9. Check the copy. It must say `OK`:

   ```bash
   echo "aaf92b4bc1bfa272b56fd8c88e6c524f63600832b5879524cffe03357b4fa50b  $HOME/Downloads/start-gui-installer.sh" | sha256sum -c
   ```

10. Eject and unplug the second stick, then run the script and wait for **Ready**. This took about 20 minutes on a 4-core i5-6400T:

    ```bash
    sudo bash ~/Downloads/start-gui-installer.sh
    ```

11. Make sure old swap is off. The script tries to do this too:

    ```bash
    sudo swapoff -a
    ```

12. Check your disk's name, and that its `MOUNTPOINTS` are empty:

    ```bash
    lsblk -o NAME,SIZE,TRAN,MODEL,MOUNTPOINTS
    ```

## Part 4: The installer

13. Open **Install Gentoo** from the application menu, then set your location and keyboard.
14. On **Select Stage**, open **Select Architecture** and choose **Live CD (unsafe)**, last in the list.

    > [!IMPORTANT]
    > Don't choose `amd64`, even though your PC is amd64. That downloads a basic system with no desktop.
    > The page must say **Selected: livecd** and **Status: LiveCD mode** before you continue.

    This step is easy to get wrong. The entry is labelled "(unsafe)", but it is the one you want. Leave **Mirror Link** blank. The page should look like this:

    ![Select Stage page with Live CD (unsafe) chosen, showing Selected: livecd and Status: LiveCD mode](docs/assets/select-stage.png)

15. On **Partitions**, pick the right disk, then choose **Erase disk** and **Swap (no Hibernate)**. Leave encryption off.
16. On **Users**, enter your name and password. Don't use `gentoo` as the username, because that account gets deleted.
17. Check the **Summary** page, then click **Install Now**. **This erases the disk.**

## Part 5: First start

18. When it's done, restart, unplug the USB stick and log in.
19. Check `sudo`. It should ask for your password, then print `root`:

    ```bash
    sudo -k; sudo whoami
    ```

If the install fails, don't restart yet. Take a photo of the error first, because restarting means going back to step 5.

## What the script does

1. Checks that it's running on the LiveGUI USB in UEFI mode, with enough memory and internet access.
2. Installs `app-misc/calamares-gentoo-livecd`, using prebuilt packages where it can.
3. Adjusts the installer so that the new system:
   - uses Gentoo's prebuilt packages
   - asks for a password when you use `sudo`
   - doesn't add your user to the `disk` group, which gives direct access to whole drives
4. Makes the install stop with a clear message if the wrong stage was selected. This happens after the disk has been erased.
5. Turns off active swap.

Everything it installs is kept in memory, so you have to run it again if you restart the live USB.

## Troubleshooting

| Problem | Fix |
| --- | --- |
| `Wrong stage selected` or `sed: can't read /etc/sudoers` | The wrong stage was selected. Start again and choose **Live CD (unsafe)**. |
| It boots to a text login with no desktop | Same cause. Install again with **Live CD (unsafe)**. |
| **Erase disk** is missing | Cancel the installer, run `sudo swapoff -a`, then open it again. |
| The script is gone after a restart | The live system runs in memory. Copy the script over again. |
| The USB stick isn't in the boot menu | Ours had a corrupt primary GPT. The cause isn't proven, but we suspect Windows changed it. Check the stick as shown below. |

To check the stick, compare its checksum with the `.sha256` file published next to the ISO. Replace `/dev/sdX` with your USB stick and `ISO_SIZE` with the ISO's size in bytes:

```bash
sudo head -c ISO_SIZE /dev/sdX | sha256sum
```

If the checksums differ, write the image to the stick again.

## Test results

| | |
| --- | --- |
| **Image** | `livegui-amd64-20261220T170102Z.iso` |
| **PC** | Intel i5-6400T, 15 GB RAM, Intel HD 530, 240 GB WD SATA SSD |
| **Script** | Ran twice and reached "Ready" both times |

| Install | Stage | Result |
| --- | --- | --- |
| 1 | Wrong stage, not Live CD | Failed: `sed: can't read /etc/sudoers` |
| 2 | Same, with a temporary workaround for that error | Booted to text only: no KDE, no sudo, no working root password |
| 3 | amd64 stage3 | Failed with the same error as install 1 |
| 4 | Live CD (unsafe) | **Not confirmed** |

These tests used an earlier version of the script. The wrong-stage message, automatic swap-off and new on-screen instructions haven't been run on a LiveGUI USB yet.

This is the only PC it has been tested on. Encryption, dual boot and other hardware are untested.

## Text installer

`gentoo-install.sh` is a separate text-based installer. **It erases the disk you choose, and it has not been tested.**

## Credits

- [Gentoo Linux](https://www.gentoo.org)
- [Calamares](https://calamares.io)
- [calamares-gentoo-livecd](https://github.com/StefanCristian/calamares-gentoo-livecd) by StefanCristian
- [Gentoo patches for Calamares](https://github.com/TableFlipper9/calamares) by TableFlipper9

## Licence

[MIT](LICENSE)
