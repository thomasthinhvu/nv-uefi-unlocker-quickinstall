# nv-uefi-unlocker quick deploy (Windows)

Một lệnh để build USB unlock nv-uefi-unlocker cho GPU NVIDIA của máy bạn: tự tải release, kiểm tra hash, chọn ổ USB, ghi file lên USB (không format).

**Nguồn upstream:** [physicsdolphin/nv-uefi-unlocker](https://github.com/physicsdolphin/nv-uefi-unlocker) (release v2.2.1)

## Cài đặt

Mở PowerShell rồi dán lệnh sau:

```powershell
iwr -useb https://raw.githubusercontent.com/thomasthinhvu/nv-uefi-unlocker-quickinstall/main/install.ps1 | iex
```

Hướng dẫn chi tiết: [QUICK-DEPLOY.md](QUICK-DEPLOY.md)

## My Modification update

- [26-12-22]
  - **Quick deploy:** added `install.ps1` one-line bootstrap and rewrote this README to show only the install command and upstream source.
