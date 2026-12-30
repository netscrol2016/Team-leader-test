# GitLab на NixOS

Стенд состоит из трёх ВМ QEMU. Контроллер по SSH устанавливает NixOS на две машины с Ubuntu 24.04. На `gitlab` работают GitLab, PostgreSQL, Redis и nginx. На `backup` хранятся зашифрованные копии.

## 1. Подготовить хост

Нужны Linux x86_64, Git, Nix с поддержкой flakes, 20 ГиБ свободной памяти для ВМ и порты 2222–2224 и 8080. Без KVM установка может занять несколько часов.

Скачайте [образ Ubuntu 24.04 amd64](https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img) в `~/Downloads`. Проверьте его по [подписанным контрольным суммам](https://cloud-images.ubuntu.com/noble/current/). Оставьте образ на месте — от него зависят диски обеих ВМ.

```sh
git clone https://github.com/netscrol2016/Team-leader-test.git
cd Team-leader-test
export NIX_CONFIG="extra-experimental-features = nix-command flakes"
nix develop
```

Дальше все команды выполняются на хосте из каталога проекта.

## 2. Запустить ВМ

```sh
nix flake check --no-build
./lab up ~/Downloads/noble-server-cloudimg-amd64.img
./lab controller hostname
```

Последняя команда должна вывести `controller`. Скрипт `lab` создаёт диски и ключи в `~/.local/state/gitlab-lab`. Перед первым запуском этого каталога не должно быть. Чтобы запустить уже созданные и выключенные ВМ, используйте `./lab start`.

## 3. Установить NixOS

**Установка стирает /dev/vda на обеих целевых ВМ.** Сверьте отпечатки из вывода `./lab up` с ключами стенда. Ключи root и локальных пользователей Ubuntu с UID 1000–65533 попадут в `/root/.ssh/authorized_keys` соответствующей машины с исходными ограничениями.

```sh
ssh-keygen -lf ~/.local/state/gitlab-lab/backup.pub
ssh-keygen -lf ~/.local/state/gitlab-lab/gitlab.pub
```

Если ключи совпадают, запустите установку и проверьте доступ.

```sh
./lab install
./lab ssh backup id -u
./lab ssh gitlab id -u
```

Обе команды `id -u` должны вернуть `0`. Скрипт `deploy` сначала устанавливает `backup`, затем `gitlab`. После повторной перезагрузки каждой ВМ он проверяет вход по SSH и корневую файловую систему ext4.

## 4. Опубликовать проект и проверить бэкап

Добавьте строку `127.0.0.1 gitlab.test` в `/etc/hosts` на хосте. Проверьте, что в истории Git нет секретов. Скрипт `publish` отправит текущий коммит со всей его историей в публичный проект и проверит анонимное клонирование. Рабочий каталог должен быть чистым.

```sh
./publish
./verify
```

[Проект в GitLab](http://gitlab.test:8080/root/infrastructure) доступен только с хоста. Начальный пароль пользователя `root` хранится на ВМ `gitlab` в `/var/lib/gitlab-keys/root`.

`./verify` сверяет SSH-ключи, запускает резервное копирование и проверяет содержимое полученного архива. Последняя строка вывода — имя файла `.tar.age`.

## Восстановление

В 02:00 UTC GitLab создаёт бэкап. Скрипт добавляет секреты GitLab, шифрует архив через age и отправляет его по SSH на `backup`. Локальные копии хранятся двое суток, удалённые — 30 дней.

Сохраните `~/.local/state/gitlab-lab/recovery.agekey` отдельно от стенда. Без этого ключа расшифровать архив нельзя.

**Восстановление заменяет данные и секреты GitLab.** Сначала сделайте снимок ВМ и проверьте, что версия и редакция GitLab совпадают с исходными. Подставьте имя архива из списка без пути.

```sh
./lab ssh backup ls -lt /srv/backups
./restore ИМЯ_АРХИВА.tar.age --replace-gitlab
```

## Где менять конфигурацию

- [flake.nix](flake.nix) собирает три системы. Версии зависимостей закреплены в `flake.lock`.
- [controller.nix](controller.nix) включает в образ контроллера установщик, обе целевые системы и скрипты разметки.
- [common.nix](common.nix) задаёт разметку disko, загрузчик GRUB для BIOS, DHCP и SSH.
- [gitlab.nix](gitlab.nix) настраивает GitLab и отправку бэкапов. [backup.nix](backup.nix) ограничивает доступ к архивам и удаляет старые копии.
