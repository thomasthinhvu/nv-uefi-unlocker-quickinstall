# nv-uefi-unlocker quick deploy (Windows)

One-click helper that builds the nv-uefi-unlocker USB stick for the NVIDIA GPUs in your PC.

## Use it

1. Copy `quick-deploy-usb.ps1` anywhere, for example your Desktop.
2. Plug in a USB stick formatted as FAT32 (removable drive). Back up anything on it first.
3. Open PowerShell in that folder and run:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\quick-deploy-usb.ps1
   ```

4. Pick the stick's drive letter, then type `DEPLOY <letter>` to confirm.

The script downloads the pinned upstream release (v2.2.1 from physicsdolphin/nv-uefi-unlocker), checks its SHA256, builds the stick for this machine, copies it onto the stick, and deletes its temporary folder when it succeeds. It does not format the stick and does not delete files on it.

Options: `-Drive E` skips the drive menu, `-Family 40` forces a GPU family, `-KeepWork` keeps the downloaded files.

## After deploying

- Turn off Fast Startup (`powercfg /h off` as admin) so shutdown is a real cold boot.
- Boot from the stick in UEFI mode. The unlock must run again after every cold boot.
- Check the result with `ssdiag` run as administrator.

## Safety

- Unlocking is unofficial and runs at your own risk. Read the upstream README and FAQ first.
- The script never formats a drive and never deletes files on the stick.
- C: and non-removable drives are refused.
- Secure Boot must be off, or the loader must be signed and trusted. See the upstream FAQ.
