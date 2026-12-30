# GitLab на NixOS

Контроллер по SSH переустанавливает две ВМ Ubuntu в NixOS. На одной работает GitLab, на второй хранятся зашифрованные бэкапы.

Нужны Linux x86_64, Nix с flakes, 20 ГиБ ОЗУ для ВМ, свободные порты 2222–2224 и 8080, [образ Ubuntu 24.04](https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img).

**Запуск стирает /dev/vda обеих гостевых ВМ, переносит SSH-ключи пользователей в root и публикует историю Git в локальном GitLab.**

```sh
./test-lab ~/Downloads/noble-server-cloudimg-amd64.img
```

Добавьте `127.0.0.1 gitlab.test` в `/etc/hosts`. [Открыть проект](http://gitlab.test:8080/root/infrastructure).

Бэкапы создаются в 02:00 UTC и хранятся 30 дней на `backup` в `/srv/backups`. Сохраните ключ `~/.local/state/gitlab-lab/recovery.agekey` отдельно.
