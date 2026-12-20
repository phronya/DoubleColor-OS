#!/usr/bin/env bash
# apply.sh — переносит оформление и настройки DeltaCore OS в уже
# установленную систему.
#
#   apply.sh /mnt
#
# Скрипт рассчитан на запуск из живой системы: все файлы берутся из
# /usr/share/doublecolor/branding.
set -euo pipefail

TARGET="${1:-}"
BRAND="/usr/share/doublecolor/branding"

[ -n "$TARGET" ] || { echo "ОШИБКА: укажите корень целевой системы, например /mnt" >&2; exit 1; }
[ -d "$TARGET/etc" ] || { echo "ОШИБКА: в $TARGET нет каталога /etc" >&2; exit 1; }
[ -d "$BRAND" ] || { echo "ОШИБКА: нет $BRAND" >&2; exit 1; }

say() { printf '   %s\n' "$*"; }

# --- версия и сведения о системе -----------------------------------------
install -Dm644 "$BRAND/os-release" "$TARGET/usr/lib/os-release"
if [ -f "$TARGET/etc/os-release" ] && [ ! -L "$TARGET/etc/os-release" ]; then
    install -Dm644 "$BRAND/os-release" "$TARGET/etc/os-release"
fi
install -Dm644 "$BRAND/lsb-release" "$TARGET/etc/lsb-release"
install -Dm644 "$BRAND/issue" "$TARGET/etc/issue"
say "/usr/lib/os-release (DeltaCore OS 1.26.12.7 beta)"

# --- быстрое выключение ---------------------------------------------------
install -Dm644 "$BRAND/systemd/10-doublecolor.conf" \
    "$TARGET/etc/systemd/system.conf.d/10-doublecolor.conf"
install -Dm755 "$BRAND/system-shutdown/doublecolor-poweroff.sh" \
    "$TARGET/usr/lib/systemd/system-shutdown/doublecolor-poweroff.sh"
say "/etc/systemd/system.conf.d, system-shutdown"

# --- заставка загрузки и выключения --------------------------------------
install -Dm644 "$BRAND/plymouth/plymouthd.conf" "$TARGET/etc/plymouth/plymouthd.conf"
install -d "$TARGET/usr/share/plymouth/themes/doublecolor"
for file in doublecolor.plymouth doublecolor.script logo.png ring_left.png ring_right.png bar.png bar_bg.png; do
    install -m644 "$BRAND/plymouth/$file" \
        "$TARGET/usr/share/plymouth/themes/doublecolor/$file"
done
say "/usr/share/plymouth/themes/doublecolor"

# --- заставка ALT Education ----------------------------------------------
install -d "$TARGET/usr/share/plymouth/themes/education" \
           "$TARGET/usr/share/plymouth/themes/bgrt-alt"
cp -a "$BRAND/plymouth/alt/education/." "$TARGET/usr/share/plymouth/themes/education/"
cp -a "$BRAND/plymouth/alt/bgrt-alt/." "$TARGET/usr/share/plymouth/themes/bgrt-alt/"
say "/usr/share/plymouth/themes/education (заставка ALT Education)"

# --- окно «О системе» -----------------------------------------------------
install -Dm755 "$BRAND/about/doublecolor-about" "$TARGET/usr/local/bin/doublecolor-about"
install -Dm644 "$BRAND/about/doublecolor-about.desktop" \
    "$TARGET/usr/share/applications/doublecolor-about.desktop"
install -Dm644 "$BRAND/about/doublecolor.png" "$TARGET/usr/share/pixmaps/doublecolor.png"
say "/usr/local/bin/doublecolor-about"

# --- звук: автозапуск PipeWire в сессии -----------------------------------
install -Dm755 "$BRAND/audio/doublecolor-audio-start" "$TARGET/usr/local/bin/doublecolor-audio-start"
install -Dm644 "$BRAND/audio/doublecolor-audio.desktop" "$TARGET/etc/xdg/autostart/doublecolor-audio.desktop"
say "автозапуск звука (PipeWire, WirePlumber)"

# --- настройки: прокси и масштаб интерфейса ------------------------------
for tool in doublecolor-proxy doublecolor-scale; do
    src="/usr/local/bin/$tool"
    dst="$TARGET/usr/local/bin/$tool"
    if [ -f "$src" ] && ! [ "$src" -ef "$dst" ]; then
        install -Dm755 "$src" "$dst"
    fi
    src="/usr/share/applications/$tool.desktop"
    dst="$TARGET/usr/share/applications/$tool.desktop"
    if [ -f "$src" ] && ! [ "$src" -ef "$dst" ]; then
        install -Dm644 "$src" "$dst"
    fi
    say "/usr/local/bin/$tool"
done

# --- иконки ALT Education: Papirus-Edu -----------------------------------
if [ -f "$BRAND/alt/papirus-edu.tar.gz" ]; then
    install -d "$TARGET/usr/share/icons"
    tar -xzf "$BRAND/alt/papirus-edu.tar.gz" -C "$TARGET/usr/share/icons"
    say "/usr/share/icons/Papirus-Edu"
fi

# --- единый список приложений --------------------------------------------
install -Dm644 "$BRAND/menus/plasma-applications.menu" \
    "$TARGET/etc/xdg/menus/plasma-applications.menu"
say "/etc/xdg/menus/plasma-applications.menu"

# --- быстрый вход: без индексации файлов ---------------------------------
baloo_src=/etc/xdg/baloofilerc
baloo_dst="$TARGET/etc/xdg/baloofilerc"
if [ -f "$baloo_src" ] && ! [ "$baloo_src" -ef "$baloo_dst" ]; then
    install -Dm644 "$baloo_src" "$baloo_dst"
    say "/etc/xdg/baloofilerc (индексация файлов выключена)"
fi

# --- настройки ядра: меньше прерываний и рывков на USB-носителе ----------
sysctl_src=/etc/sysctl.d/99-work.conf
sysctl_dst="$TARGET/etc/sysctl.d/99-work.conf"
if [ -f "$sysctl_src" ] && ! [ "$sysctl_src" -ef "$sysctl_dst" ]; then
    install -Dm644 "$sysctl_src" "$sysctl_dst"
    say "/etc/sysctl.d/99-work.conf"
fi

# --- тема меню загрузки GRUB ---------------------------------------------
if [ -f "$TARGET/etc/default/grub" ] || [ -d "$TARGET/boot/grub" ]; then
    install -d "$TARGET/boot/grub/themes/doublecolor"
    cp -a "$BRAND/grub/." "$TARGET/boot/grub/themes/doublecolor/"
    install -Dm644 "$BRAND/grub/default-grub" "$TARGET/etc/default/grub"
    say "/boot/grub/themes/doublecolor, /etc/default/grub"
fi

# --- меню установленной системы: обычный запуск, безопасная графика,
#     диагностика, перезагрузка (пункты из $BRAND/grub/40_custom);
#     Windows и другие системы добавляет включённый 30_os-prober --------------
if [ -d "$TARGET/boot/grub" ] && [ -f "$BRAND/grub/40_custom" ]; then
    install -Dm755 "$BRAND/grub/40_custom" "$TARGET/etc/grub.d/40_custom"
    grub_uuid="$(findmnt -no UUID "$TARGET" 2>/dev/null || true)"
    if [ -n "$grub_uuid" ]; then
        sed -i "s/@ROOTUUID@/${grub_uuid}/g" "$TARGET/etc/grub.d/40_custom"
    fi
    for script in 10_linux 20_linux_xen 30_uefi-firmware 31_efi_bootnext; do
        if [ -f "$TARGET/etc/grub.d/$script" ]; then
            chmod -x "$TARGET/etc/grub.d/$script"
        fi
    done
    if [ -f "$TARGET/etc/grub.d/30_os-prober" ]; then
        chmod +x "$TARGET/etc/grub.d/30_os-prober"
        if [ ! -x "$TARGET/usr/bin/os-prober" ]; then
            say "ВНИМАНИЕ: в $TARGET нет os-prober — установите пакет os-prober, иначе Windows не найдётся"
        fi
        say "/etc/grub.d/30_os-prober включён (Windows и другие системы)"
    fi
    rm -f "$TARGET/boot/grub/custom.cfg"
    say "/etc/grub.d/40_custom (DeltaCore OS: обычный запуск, безопасная графика, диагностика)"
fi

exit 0
