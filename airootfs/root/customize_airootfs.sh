#!/usr/bin/env bash
# DeltaCore OS: настройка готового образа.
# mkarchiso запускает этот файл в chroot после установки пакетов и удаляет его.
set -euo pipefail

BRAND="/usr/share/doublecolor/branding"

echo "==> локали"
locale-gen

echo "==> сведения о системе и версия"
install -Dm644 "$BRAND/os-release"  /usr/lib/os-release
install -Dm644 "$BRAND/lsb-release" /etc/lsb-release
install -Dm644 "$BRAND/issue"       /etc/issue

echo "==> быстрое и предсказуемое выключение"
install -Dm644 "$BRAND/systemd/10-doublecolor.conf" \
    /etc/systemd/system.conf.d/10-doublecolor.conf
install -Dm755 "$BRAND/system-shutdown/doublecolor-poweroff.sh" \
    /usr/lib/systemd/system-shutdown/doublecolor-poweroff.sh

echo "==> Plymouth отключён на Live (заставка остаётся в установленной системе)"
# Без хука в initramfs Plymouth стартует уже после переключения корня и при
# сбое скриптовой темы оставляет консоль в графическом режиме — со стороны
# это выглядит как чёрный экран. На живом носителе он не нужен.
install -d /usr/share/plymouth/themes/doublecolor
for file in doublecolor.plymouth doublecolor.script logo.png panel.png bar.png bar_bg.png ring_left.png ring_right.png; do
    install -m644 "$BRAND/plymouth/$file" /usr/share/plymouth/themes/doublecolor/"$file"
done
install -Dm644 "$BRAND/plymouth/plymouthd.conf" /etc/plymouth/plymouthd.conf

# заставка ALT Education (две темы: education и bgrt-alt)
install -d /usr/share/plymouth/themes/education /usr/share/plymouth/themes/bgrt-alt
cp -a "$BRAND/plymouth/alt/education/." /usr/share/plymouth/themes/education/
cp -a "$BRAND/plymouth/alt/bgrt-alt/." /usr/share/plymouth/themes/bgrt-alt/
for unit in plymouth-start.service plymouth-quit.service plymouth-quit-wait.service \
            plymouth-read-write.service plymouth-poweroff.service \
            plymouth-reboot.service plymouth-halt.service; do
    ln -sfn /dev/null "/etc/systemd/system/$unit"
done

echo "==> звук: PipeWire для всех пользователей"
# Без global-enable сокеты PipeWire не стартуют ни в Live, ни в установленной
# системе: звука нет, хотя карта видна в aplay.
systemctl --global enable pipewire.socket pipewire-pulse.socket wireplumber.service 2>/dev/null || true

echo "==> звук: автозапуск в сессии"
install -Dm755 "$BRAND/audio/doublecolor-audio-start" /usr/local/bin/doublecolor-audio-start
install -Dm644 "$BRAND/audio/doublecolor-audio.desktop" /etc/xdg/autostart/doublecolor-audio.desktop

echo "==> заставка при выключении"
# Plymouth на Live не запускается при загрузке (нет хука в initramfs), но режим
# shutdown работает и без него: unit гасит консоль логотипом перед питанием.
cat > /etc/systemd/system/doublecolor-shutdown-splash.service <<'SPLASH'
[Unit]
Description=Заставка DeltaCore OS при выключении
DefaultDependencies=no
Before=systemd-poweroff.service systemd-halt.service systemd-reboot.service
After=display-manager.service
Conflicts=plymouth-poweroff.service plymouth-halt.service plymouth-reboot.service

[Service]
Type=forking
StandardInput=tty
TTYPath=/dev/tty1
ExecStart=/usr/bin/plymouthd --mode=shutdown
ExecStartPost=-/usr/bin/plymouth show-splash
RemainAfterExit=yes

[Install]
WantedBy=shutdown.target
SPLASH
systemctl enable doublecolor-shutdown-splash.service 2>/dev/null || true

echo "==> иконки ALT Education: Papirus-Edu"
if [ -f "$BRAND/alt/papirus-edu.tar.gz" ]; then
    install -d /usr/share/icons
    tar -xzf "$BRAND/alt/papirus-edu.tar.gz" -C /usr/share/icons
fi

echo "==> окно «О системе»"
install -Dm755 "$BRAND/about/doublecolor-about" /usr/local/bin/doublecolor-about
install -Dm644 "$BRAND/about/doublecolor-about.desktop" \
    /usr/share/applications/doublecolor-about.desktop
install -Dm644 "$BRAND/about/doublecolor.png" /usr/share/pixmaps/doublecolor.png

echo "==> меню приложений одним списком (как в Windows 7)"
install -Dm644 "$BRAND/menus/plasma-applications.menu" \
    /etc/xdg/menus/plasma-applications.menu

echo "==> готово"
