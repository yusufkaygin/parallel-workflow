# slot-workflow Kurulum ve Kullanim Rehberi

Bu belge, `slot-workflow` aracini kendi projenizde sifirdan kurmak ve gunluk gelistirme akisinda kullanmak icin pratik bir referanstir.

## Ne ise yarar

Birden fazla AI agent veya paralel worker ayni checkout icinde calisirsa:

- dosyalar carpisir
- local state kirlenir
- review hangi degisiklik icin yapiliyor belirsizlesir

`slot-workflow` bu sorunu iki katmanla cozer:

- `primary checkout`: ana repo, review ve test alani
- `slot`: tek bir agent veya task icin izole detached worktree

Hedef:

- agent degisiklikleri ana repo ile karismasin
- ana repo sadece entegrasyon, review ve test alani olsun
- commit sadece ana repo icinde atilsin

## Temel komutlar

Tek repo komutlari:

- `slot create <slot> [base-ref]`
- `slot promote <slot>`
- `slot sync <slot>`
- `slot drop <slot>`
- `slot vscode-sync`

Coklu repo komutlari:

- `slot promote-pair <slot> <repo-a> <repo-b> [more-repos...]`
- `slot sync-pair <slot> <repo-a> <repo-b> [more-repos...]`
- `slot sync-all <repo-a> <repo-b> [more-repos...]`

Buradaki `pair` ismi, tipik `client + server` akisini hedefler ama komutlar 2'den fazla sibling repo ile de calisabilir.

## Guvenlik davranislari

- `promote`, ana checkout dirty ise durur
- `promote-pair`, hedef repolardan biri dirty ise durur
- `sync`, slot dirty ise local degisikligi silmemek icin durur
- `sync-pair` ve `sync-all`, hedef slotlardan biri dirty ise durur
- `sync`, `sync-pair` ve `sync-all`, ana checkout dirty ise sadece warning verir ve yalniz `HEAD` commit'ini baz alir
- `promote`, `.env`, `node_modules`, `dist`, `coverage`, `*.log`, `*.patch` gibi riskli path'leri bloklar
- `promote`, gecici index kullandigi icin preflight hata verirse slot staging durumunu bozmaz

## Varsayilan klasor yapisi

Eger repo'nuz buysa:

```text
/c/Users/<you>/projects/api
```

slotlar sunun altina acilir:

```text
/c/Users/<you>/projects/worktrees/api/w-1
```

Coklu repo senaryosunda beklenen sibling yapi:

```text
/c/Users/<you>/projects/client
/c/Users/<you>/projects/server
/c/Users/<you>/projects/worktrees/client/w-1
/c/Users/<you>/projects/worktrees/server/w-1
```

## Gereksinimler

Zorunlu:

- Git
- Bash veya Git Bash
- hedef proje bir Git reposu olmali

Opsiyonel:

- Node.js
  - sadece `slot vscode-sync` ve `SLOT_VSCODE_AUTO_SYNC=1` icin gerekir

## Hizli kurulum

Komutlari hedef repo icinden calistirin:

```bash
bash /path/to/slot-workflow/bin/slot create w-1
bash /path/to/slot-workflow/bin/slot promote w-1
bash /path/to/slot-workflow/bin/slot sync w-1
bash /path/to/slot-workflow/bin/slot drop w-1
```

Daha rahat kullanim icin `~/.bashrc` icine ekleyin:

```bash
slot() {
  bash "/path/to/slot-workflow/bin/slot" "$@"
}
```

Sonra:

```bash
source ~/.bashrc
```

Artik:

```bash
slot create w-1
slot promote w-1
slot sync w-1
slot drop w-1
```

## Onerilen gunluk akis

1. Ana checkout'u temiz tut.
2. Her task veya agent icin ayri slot ac.
3. Agent sadece kendi slot'u icinde calissin.
4. Isi ana checkout'a `slot promote <slot>` ile tasi.
5. Review ve test ana checkout icinde yap.
6. Commit sadece ana checkout icinde atilsin.
7. Slot tekrar kullanilacaksa `slot sync <slot>` veya `slot drop <slot>` kullan.

## Iki repo ile calisma

Tipik ornek:

```text
client
server
```

Ayni slotu iki repoya birden promote etmek icin:

```bash
slot promote-pair w-1 client server
```

Ayni slotu iki repoda birden sync etmek icin:

```bash
slot sync-pair w-1 client server
```

Tum slotlari iki repoda birden sync etmek icin:

```bash
slot sync-all client server
```

Bu komutlar sibling repo yapisini bekler. Farkli bir parent klasor kullaniyorsan `SLOT_GROUP_ROOT` set edebilirsin.

## VS Code ile kullanmak

Hazir ornek dosyalar:

- [examples/vscode/tasks.json](./examples/vscode/tasks.json)
- [examples/vscode/settings.json](./examples/vscode/settings.json)

### Tasks

[examples/vscode/tasks.json](./examples/vscode/tasks.json) dosyasini hedef repoya `.vscode/tasks.json` olarak kopyala.

`__SLOT_BIN__` yerini gercek path ile degistir:

```text
/c/Users/<you>/software-tools/slot-workflow/bin/slot
```

Ornek task seti sunlari icerir:

- `Slot: Repo`
- `Slot: Repo Pair`
- `Slot: Sync All`
- `Slot: VS Code Sync`

Bu task setinde tek repo task'i su env ile gelir:

```text
SLOT_VSCODE_AUTO_SYNC=1
```

Bu sayede `create` ve `drop` sonrasinda `.vscode/settings.json` icindeki `git.scanRepositories` listesi otomatik guncellenebilir.

### Source Control icinde slotlari gostermek

Eger:

- Explorer sadece ana repo olsun
- Source Control ana repo + slot repolarini da gostersin

istiyorsan [examples/vscode/settings.json](./examples/vscode/settings.json) dosyasini `.vscode/settings.json` olarak kullan.

`__REPO_NAME__` yerini kendi repo adinla degistir.

Onemli ayarlar:

- `git.scanRepositories`
- `git.detectWorktrees`
- `scm.alwaysShowRepositories`
- `scm.repositories.selectionMode = "multiple"`
- `scm.repositories.explorer = false`

Manuel olarak ayni listeyi uretmek icin:

```bash
slot vscode-sync
```

Otomatik istersen:

```bash
SLOT_VSCODE_AUTO_SYNC=1
```

## Ortam degiskenleri

- `SLOT_REPO_ROOT`
  - tek repo komutlari icin hedef repo override eder

- `SLOT_WORKTREE_HOME`
  - worktree parent klasorunu override eder

- `SLOT_GROUP_ROOT`
  - coklu repo komutlari icin sibling repolarin parent klasorunu override eder

- `SLOT_VSCODE_AUTO_SYNC`
  - `1`, `true` veya `yes` ise `create` ve `drop` sonrasinda VS Code scan ayarini gunceller

## Faydali ornekler

Mevcut `HEAD` uzerinden slot ac:

```bash
slot create w-1
```

Belirli bir ref uzerinden slot ac:

```bash
slot create w-2 main
```

Slot degisikliklerini ana checkout'a tasi:

```bash
slot promote w-1
```

Slotu ana checkout `HEAD`'ine esitler:

```bash
slot sync w-1
```

VS Code `scanRepositories` listesini guncelle:

```bash
slot vscode-sync
```

Bir slotu iki repoya birden promote et:

```bash
slot promote-pair w-1 client server
```

Bir slotu iki repoda birden sync et:

```bash
slot sync-pair w-1 client server
```

Tum slotlari iki repoda birden sync et:

```bash
slot sync-all client server
```

## Testler

Hazir smoke test dosyalari:

- [tests/smoke.sh](./tests/smoke.sh)
- `tests/multirepo-smoke.sh`

Calistirmak icin:

```bash
bash tests/smoke.sh
bash tests/multirepo-smoke.sh
```

## Son not

Bu toolkit'in cekirdegi sade tutulmustur:

- proje koduna bagimli degil
- CI yapinizi degistirmez
- tek repo veya coklu repo akisi icin uyarlanabilir

Ihtiyac arttikca proje-ozel katmanda daha ileri seyler eklenebilir:

- create/drop ile otomatik VS Code settings guncelleme
- repo ciftleri icin tek task'lik Run Task akisi
- proje bazli ek guard'lar
