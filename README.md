# slot-workflow

Local, inceleme-öncelikli geliştirme akışları için taşınabilir Git worktree slot aracı.

Bu araç şu kurulum için tasarlandı:

- ana checkout temiz ve incelenebilir kalır
- AI ajanları veya paralel çalışanlar kodu izole worktree slotlarında düzenler
- değişiklikler ana checkout'a commit edilmemiş normal `Changes` olarak geri taşınır
- inceleme, test ve commit yalnızca ana checkout içinde yapılır

## Hangi sorunu çözer?

Birden fazla ajan aynı working tree içine yazınca dosyalar çakışır, local durum gürültülü hale gelir ve gerçekten neyin gönderileceğini görmek zorlaşır.

`slot-workflow` bunu basit bir modele indirger:

- `primary checkout`: ana inceleme ve test alanın
- `slot`: tek bir ajan veya tek bir görev için ayrılmış izole detached worktree

Böylece entegrasyon adımı açık kalır; worker commit'lerini ana geçmişine taşımak zorunda kalmazsın.

## Temel davranışlar

- `slot create <ad>` mevcut ana checkout `HEAD`'inden detached bir worktree slotu açar
- `slot promote <ad>` slot içindeki her şeyi stage eder, ana checkout'a normal `Changes` olarak uygular, sonra slotu temizler
- `slot sync <ad>` slotu ana checkout'un güncel `HEAD` commit'ine sıfırlar
- `slot drop <ad>` slotu zorlayarak kaldırır

Güvenlik korumaları:

- ana checkout dirty ise `promote` çalışmaz
- ana checkout dirty ise `sync` çalışmaz
- `.env`, `node_modules`, `dist`, `coverage`, `*.log`, `*.patch` gibi riskli path'ler varsa `promote` durur

## Klasör modeli

Varsayılan olarak repo yolun şu ise:

```text
/c/Users/<you>/projects/api
```

slotlar burada açılır:

```text
/c/Users/<you>/projects/worktrees/api/<slot>
```

Bunu şu değişkenlerle override edebilirsin:

- `SLOT_REPO_ROOT`
- `SLOT_WORKTREE_HOME`

## Gereksinimler

- Git
- Bash veya Git Bash
- hedef olarak kullanılacak bir Git repository

## Hızlı başlangıç

Komutları hedef repository içinde çalıştır:

```bash
bash /path/to/slot-workflow/bin/slot create w-1
bash /path/to/slot-workflow/bin/slot promote w-1
bash /path/to/slot-workflow/bin/slot sync w-1
bash /path/to/slot-workflow/bin/slot drop w-1
```

Daha kısa kullanım istiyorsan `~/.bashrc` içine bir shell function ekle:

```bash
slot() {
  bash "/path/to/slot-workflow/bin/slot" "$@"
}
```

Sonra shell'i yenile:

```bash
source ~/.bashrc
```

Artık şöyle kullanabilirsin:

```bash
slot create w-1
slot promote w-1
slot sync w-1
slot drop w-1
```

## Önerilen iş akışı

1. Ana checkout'u temiz tut.
2. Her görev veya ajan için ayrı bir slot aç.
3. Worker yalnızca kendi slotu içinde çalışsın.
4. Slot değişikliklerini ana checkout'a promote et.
5. İnceleme ve testi ana checkout içinde yap.
6. Commit'i yalnızca ana checkout içinde at.
7. Slotu tekrar kullanmadan önce sync et veya drop et.

## VS Code entegrasyonu

Hazır bir VS Code task örneği burada:

- [examples/vscode/tasks.json](./examples/vscode/tasks.json)

Kullanım:

1. Dosyayı hedef repo içinde `.vscode/tasks.json` olarak kopyala
2. `__SLOT_BIN__` alanını toolkit giriş dosyanın gerçek Git Bash path'i ile değiştir

Örnek:

```text
/c/Users/<sen>/software-tools/slot-workflow/bin/slot
```

Sonra VS Code içinde:

- `Tasks: Run Task`
- `Slot` task'ini seç
- aksiyonu seç
- slot adını gir

Bu örnek task kişisel path'lerini hardcode etmez.

## Örnek komutlar

Mevcut `HEAD`'den slot aç:

```bash
slot create w-1
```

Belirli bir ref'ten slot aç:

```bash
slot create w-2 main
```

Slot değişikliklerini ana checkout'a taşı:

```bash
slot promote w-1
```

Bir slotu güncel ana checkout'a sıfırla:

```bash
slot sync w-1
```

Bir slotu kaldır:

```bash
slot drop w-1
```

## Opsiyonel environment değişkenleri

Farklı bir hedef repository kullan:

```bash
SLOT_REPO_ROOT=/c/projects/api slot create w-1
```

Slotların tutulacağı farklı bir root klasör kullan:

```bash
SLOT_WORKTREE_HOME=/c/worktrees slot create w-1
```

## Smoke test

İzole bir smoke test dosyası dahil:

- [tests/smoke.sh](./tests/smoke.sh)

Çalıştırmak için:

```bash
bash tests/smoke.sh
```

Bu test:

- geçici bir repo oluşturur
- `create/promote/sync/drop` akışını doğrular
- dirty primary guard'ını kontrol eder
- forbidden-path guard'ını kontrol eder

## Notlar

- Bu toolkit repository yapını kendiliğinden değiştirmez.
- `SLOT_REPO_ROOT` verilmediği sürece yalnızca komutu çalıştırdığın repository üzerinde etkili olur.
- Mevcut uygulama kodundan ve CI kurulumundan izole kalacak şekilde tasarlanmıştır.
