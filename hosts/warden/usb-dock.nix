# ---
# Module: Warden USB Dock
# Description: 停用扩展坞内置的 AX88179A 网口并允许其自动休眠
# Scope: Host
# ---

{ ... }: {
  # 网卡固定在集线器的 1 号下行端口。匹配设备和上游集线器，避免禁用共用驱动的其他网卡。
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", KERNEL=="*-*.1", \
      ATTR{idVendor}=="0b95", ATTR{idProduct}=="1790", ATTR{product}=="AX88179A", ATTR{bcdDevice}=="0200", \
      ATTRS{idVendor}=="05e3", ATTRS{idProduct}=="0626", ATTRS{bcdDevice}=="0656", \
      ATTR{authorized}="0", ATTR{power/control}="auto"
  '';
}
