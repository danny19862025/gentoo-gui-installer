# Gentoo GUI Installer

Install Gentoo with a graphical installer, straight from the official LiveGUI USB.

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

## Make the USB stick

Writing the image erases the USB stick.

- **Windows:** use Rufus in **DD Image** mode. If Windows offers to format the stick afterwards, click **Cancel**.
- **Linux:** find the stick with `lsblk -o NAME,SIZE,TRAN,MODEL`, then write to it. Replace `sdX` with its name. **The wrong name erases the wrong disk.**

  ```bash
  sudo dd if=YOUR-ISO-NAME.iso of=/dev/sdX bs=4M conv=fsync,nocreat status=progress
  ```

Then copy `gui-installer/start-gui-installer.sh` onto the second stick.

## Install

1. Boot the USB stick using its `UEFI:` entry. We turned Secure Boot off.
2. Connect to the internet. Open the second stick in the file manager, then open Konsole and copy the script:

   ```bash
   mkdir -p ~/Downloads
   cp /run/media/$USER/*/start-gui-installer.sh ~/Downloads/
   ```

3. Eject the second stick, then run the script. This took about 20 minutes on a 4-core i5-6400T:

   ```bash
   sudo bash ~/Downloads/start-gui-installer.sh
   ```

4. When it says **Ready**, make sure swap is off. The script tries to do this too:

   ```bash
   sudo swapoff -a
   ```

   Then note the name of the disk you want to install to. Its `MOUNTPOINTS` should be empty:

   ```bash
   lsblk -o NAME,SIZE,TRAN,MODEL,MOUNTPOINTS
   ```

5. Open **Install Gentoo** from the application menu.
6. On **Select Stage**, open **Select Architecture** and choose **Live CD (unsafe)**, the last entry.

   > [!IMPORTANT]
   > Don't choose `amd64`, even though your PC is amd64. That downloads a basic system with no desktop.
   > The page must say **Selected: livecd** and **Status: LiveCD mode** before you continue.

   This step is easy to get wrong. The entry is labelled "(unsafe)", but it is the one you want. Leave **Mirror Link** blank. The page should look like this:

   ![Select Stage page with Live CD (unsafe) chosen, showing Selected: livecd and Status: LiveCD mode](images/select-stage.jpg)

7. On **Partitions**, check the disk name, then choose **Erase disk** and **Swap (no Hibernate)**. Leave encryption off.
8. On **Users**, pick any username except `gentoo`. That account gets deleted.
9. Check the **Summary** page, then click **Install Now**.
10. When it finishes, restart, remove the USB stick and log in.
11. Check that `sudo` works. It should ask for your password, then print `root`:

    ```bash
    sudo -k; sudo whoami
    ```

If the install fails, take a photo of the error before you restart. Restarting clears the live system, so you would have to copy and run the script again.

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
