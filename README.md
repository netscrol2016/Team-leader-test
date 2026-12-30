# GitLab и бэкапы на двух ВМ

Команды выполняются с рабочего компьютера под Linux x86_64 с Git и Nix. На двух ВМ уже должна стоять Ubuntu. Третья ВМ не нужна.

**Установка стирает системный диск каждой ВМ.** Сначала сделайте снимки обеих машин и проверьте доступ к консоли гипервизора. Если нужно только попробовать установку локально, см. [стенд QEMU](LAB.md).

## 1. Проверить доступ

Для каждой ВМ нужен один несъёмный диск с корнем на обычном разделе, x86_64, BIOS или UEFI без Secure Boot, доступный kexec и один IPv4 по DHCP с постоянной привязкой. Для статической сети, LVM или нескольких дисков нужна отдельная конфигурация. Для GitLab выделите хотя бы 8 ГиБ ОЗУ, для бэкапов — 4 ГиБ.

В примере GitLab получает адрес `192.168.1.20`, сервер бэкапов — `192.168.1.21`. Замените их своими. Пользователю Ubuntu нужен `sudo` без пароля. Установочные ключи должны работать без запроса пароля.

```sh
git clone https://github.com/netscrol2016/Team-leader-test.git
cd Team-leader-test
export NIX_CONFIG="extra-experimental-features = nix-command flakes"
nix develop .#pair
```

```sh
export GITLAB_IP=192.168.1.20 BACKUP_IP=192.168.1.21
export GITLAB_KEY="$HOME/.ssh/gitlab" BACKUP_KEY="$HOME/.ssh/backup"
ssh -i "$GITLAB_KEY" "ubuntu@$GITLAB_IP" 'sudo -n id -u'
ssh -i "$BACKUP_KEY" "ubuntu@$BACKUP_IP" 'sudo -n id -u'
```

При первом входе сверьте отпечатки SSH с консолью ВМ. Обе команды должны вернуть `0`. Другие логины задаются через `GITLAB_USER` и `BACKUP_USER`. Для внешнего проброса на гостевой порт 22 задайте `GITLAB_PORT` и `BACKUP_PORT`, при проверке SSH укажите соответствующий `-p`.

GitLab должен видеть сервер бэкапов по SSH на порту 22. Если между ВМ используется внутренняя сеть, задайте `export BACKUP_LAN_IP=192.168.1.21`. Веб-интерфейс работает по HTTP на порту 8080. Ограничьте доступ доверенной сетью.

## 2. Подготовить установку

```sh
./pair prepare
cat ~/.local/state/gitlab-pair/layout.json
```

Проверьте адреса, диски, режим загрузки и отпечатки ключей. Скрипт собирает обе системы на рабочем компьютере. На этом этапе диски ВМ не меняются.

Ключи из `.ssh/authorized_keys` у root и пользователей с UID 1000–65533 получат доступ к root на своей ВМ. Ограничения в строках сохраняются. Сверьте списки в `~/.local/state/gitlab-pair/{backup,gitlab}-files/root/.ssh/authorized_keys`.

Сохраните `~/.local/state/gitlab-pair/recovery.agekey` отдельно. Без него архивы не расшифровать. Для другой пары ВМ задайте новый путь в `PAIR_DIR`.

## 3. Установить NixOS

Сначала установите сервер бэкапов. Аргумент после `--erase` должен совпадать с адресом из шага 1.

```sh
./pair install backup --erase "$BACKUP_IP"
./pair ssh backup 'hostname; id -u; findmnt -no SOURCE,FSTYPE /'
```

Проверьте имя `backup`, UID `0` и файловую систему `ext4`. Затем установите GitLab.

```sh
./pair install gitlab --erase "$GITLAB_IP"
./pair ssh gitlab systemctl is-active gitlab postgresql gitlab-backup.timer
```

Скрипт повторно проверяет диск и ключи, запускает `nixos-anywhere` по SSH и проверяет вход под root после перезагрузки. При сбое смотрите `~/.local/state/gitlab-pair/wait.log` и консоль ВМ.

## 4. Опубликовать проект и проверить бэкап

`publish` отправляет текущий коммит и всю его историю в публичный проект. Проверьте историю на наличие секретов и убедитесь, что рабочая копия чистая.

```sh
./pair publish
./pair verify
```

Проект доступен по адресу `http://192.168.1.20:8080/root/infrastructure`. Начальный пароль root находится на ВМ GitLab в `/var/lib/gitlab-keys/root`. Команда `verify` сверяет ключи, запускает бэкап и выводит имя проверенного архива.

## Восстановление

В 02:00 UTC GitLab создаёт копию, добавляет секреты, шифрует архив через age и отправляет его на `backup`. Локальные копии хранятся двое суток, удалённые — 30 дней.

**Восстановление заменяет данные и секреты GitLab.** Сделайте снимок ВМ и проверьте совпадение версии и редакции GitLab. Укажите имя архива без пути.

```sh
./pair ssh backup ls -lt /srv/backups
./pair restore ИМЯ_АРХИВА.tar.age --replace-gitlab
```

## Конфигурация

[flake.nix](flake.nix) собирает системы по параметрам из `layout.json`. В [common.nix](common.nix) заданы разметка disko, загрузчик, DHCP и SSH. [gitlab.nix](gitlab.nix) отвечает за GitLab и отправку архивов, [backup.nix](backup.nix) — за приём и очистку. [pair](pair) проверяет исходные ВМ и вызывает общие функции установки из [deploy](deploy).
