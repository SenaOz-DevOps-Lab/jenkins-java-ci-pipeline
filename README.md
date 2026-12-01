# jenkins-java-ci-pipeline

Automated, reproducible, and secure CI platform for Java teams featuring Jenkins, SonarQube quality gates, and artifact management.

SenaOz DevOps Lab Java ekibi için CI platformu. Geliştiriciler kod push ettiğinde testler çalışır, kod kalitesi denetlenir, geçen sürümler artifact deposuna yüklenir.

## Mimari

```
git push ──► Jenkins ──► mvn test ──► SonarQube ──► Quality Gate
                                                     ├─ ❌ kaldı  → pipeline durur
                                                     └─ ✅ geçti  → .jar Nexus'a yüklenir
```

## Bileşenler

| Servis     | Adres                  | Görevi                          |
|------------|------------------------|---------------------------------|
| Jenkins    | http://localhost:8080  | Pipeline'ları çalıştırır        |
| SonarQube  | http://localhost:9000  | Kod kalitesi analizi            |
| Nexus      | http://localhost:8081  | Artifact (.jar) deposu          |

## Kurulum

Jenkins, SonarQube ve Nexus'u bilgisayara tek tek kurmuyoruz. Hepsi Docker içinde, hazır image'lardan çalışıyor. Kurulumun tarifi `docker-compose.yml` dosyasında.

### Ön koşullar

- **Docker Desktop** kurulu ve açık olmalı (sol altta "Engine running" yeşil yanmalı)
- **~8,5 GB boş RAM** — servislerin bellek sınırları toplamı bu kadar (Jenkins 2 GB, SonarQube 3 GB, PostgreSQL 512 MB, Nexus 3 GB)
- **~20 GB boş disk** — image'lar ve volume'lar için

### İlk kurulum

Şifreler repoda durmuyor, `.env` dosyasında duruyor. Bu dosya git'e girmiyor, o yüzden herkes kendi bilgisayarında oluşturuyor:

```powershell
copy .env.example .env
notepad .env
```

`.env` içindeki `degistir-beni` yazan yere kendi güçlü şifreni yaz ve kaydet. `.env` yoksa compose çalışmaz, hata verip durur — bu bilerek böyle, şifresiz kurulum olmasın diye.

Dosyada hata var mı diye kontrol etmek için (bir şey yazmazsa sorun yok demek):

```powershell
docker compose config --quiet
```

### Servisleri başlatma

Servisleri **hepsini birden değil, tek tek** başlatıyoruz. Hepsi aynı anda açılırsa bilgisayarın RAM'i yetmeyebilir. O gün hangisiyle çalışıyorsan onu aç:

```powershell
docker compose up -d jenkins     # Jenkins
docker compose up -d sonarqube   # SonarQube (veritabanını kendisi önce başlatır)
docker compose up -d nexus       # Nexus
```

İlk seferde image'lar indirildiği için birkaç dakika sürebilir.

Çalışıyor mu bakmak için:

```powershell
docker compose ps
```

İşin bitince RAM'i boşaltmak için durdur (veriler silinmez):

```powershell
docker compose stop jenkins
```

**Jenkins'in ilk admin şifresi:** Jenkins ilk kez açılınca bir şifre üretir. Şu komutla görebilirsin:

```powershell
docker logs jenkins
```

Yıldızlarla çevrili kısımda yazıyor. Sonra http://localhost:8080 adresine gidip bu şifreyle giriş yap.

> 🔒 Log paylaşırken içinde şifre olup olmadığına bak, varsa sil.

### ⚠️ Dikkat: `down` ve `down -v` aynı şey değil

| Komut | Ne yapar? |
|---|---|
| `docker compose down` | Container'ları siler, **volume'lar kalır**. Tekrar `up` yapınca tüm ayarlar yerinde. |
| `docker compose down -v` | Container'ları **ve volume'ları** siler. Jenkins ayarları, SonarQube analizleri, Nexus'taki dosyalar — **hepsi gider, geri gelmez.** |

Bu yüzden biz sadece `down` (ya da `stop`) kullanıyoruz. `-v` alışkanlık yapılmaz.

**Sürüm yükseltirken:** `down` bile gerekmez. `docker-compose.yml` içinde image sürümünü değiştir, sonra `docker compose up -d <servis>` yaz. Compose sadece o container'ı yeniler, volume aynı kalır.

## Katkı kuralları

- `main` branch'ine doğrudan push yapılmaz; her değişiklik bir **Pull Request** ile gelir.
- Her iş bir ticket'a (GitHub Issue) bağlıdır.
- Branch adı: `feature/OPS-<no>-<kisa-aciklama>`
- Commit mesajı: `OPS-<no>: <ne yapıldı>` 
- Şifre, token, anahtar **asla** repoya girmez 

## Backlog

| Ticket | İş |
|--------|----|
| OPS-1  | Repo iskeleti ve kurallar |
| OPS-2  | Jenkins + SonarQube + PostgreSQL + Nexus compose kurulumu |
| OPS-3  | Jenkins ilk kurulum ve güvenlik |
| OPS-4  | Build agent, controller'da build kapatma |
| OPS-5  | SonarQube entegrasyonu ve Quality Gate |
| OPS-6  | Nexus repo'ları ve deploy kullanıcısı |
| OPS-7  | Uygulama repo'su (spring-petclinic fork) + Jenkinsfile |
| OPS-8  | Paralel stage, sürümleme, deploy + rollback |
| OPS-9  | Yedekleme ve runbook |

## Sorumlu

DevOps ekibi — SenaOz-DevOps-Lab
_(Senaryo: Bu proje, gerçek bir şirketin DevOps ekibi gibi çalışılarak geliştirilmektedir. Her iş bir ticket (OPS-n) ile açılır, kendi branch'inde yapılır, Pull Request ve code review ile `main`'e alınır. "SenaOz DevOps Lab" öğrenme amaçlı bir laboratuvar organizasyonudur.)_
