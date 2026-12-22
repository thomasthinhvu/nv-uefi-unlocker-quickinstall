# nv-uefi-unlocker quick deploy (Windows)

One-click helper that puts the nv-uefi-unlocker USB stick together for this PC.

## Steps

1. Download the release zip from https://github.com/physicsdolphin/nv-uefi-unlocker/releases (v2.2.1) and extract it to a folder, for example `C:\nv-unlock-221`.
2. Copy `quick-deploy-usb.ps1` from this repo into that same folder (next to `make-usbroot.ps1`).
3. Plug in the USB stick (FAT32, removable).
4. Open PowerShell in that folder and run:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\quick-deploy-usb.ps1
   ```

5. Pick the stick's drive letter, then type `DEPLOY <letter>` to confirm.

The script checks SHA256SUMS, builds the stick for the NVIDIA GPUs in this machine, and copies it onto the stick. It does not format the stick.

## After deploying

- Turn off Fast Startup (`powercfg /h off` as admin) so shutdown is a real cold boot.
- Boot from the stick in UEFI mode. The unlock must run again after every cold boot.
- Check the result with `ssdiag` run as administrator.

## Safety

- The script never formats a drive and never deletes files on the stick.
- C: and non-removable drives are refused.
- Secure Boot must be off, or the loader must be signed and trusted. See the upstream FAQ.
