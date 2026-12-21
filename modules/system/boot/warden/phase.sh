# 固件时钟使用 UTC，上海的 05 / 08 / 17 / 20 时对应前一日 21 时及当日 00 / 09 / 12 时。
case "$(date -u +%H || true)" in
    21|22|23) phase=Dawn ;;
    0[0-8]) phase=Noon ;;
    09|10|11) phase=Sunset ;;
    *) phase=Night ;;
esac
ln -sfn "/etc/plymouth/themes/warden/$phase.png" /run/plymouth/warden-sky.png || true
