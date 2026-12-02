# Nexus: Artifact Deposu ve Deploy Kullanıcısı (OPS-6)

Bu belge, Nexus'u nasıl kurduğumuzu ve Jenkins'in Nexus'a **neden admin olarak değil, kısıtlı bir kullanıcıyla** bağlandığını anlatıyor.

## Nexus ne işe yarıyor?

Pipeline sonunda bir `.jar` dosyası çıkar (paketlenmiş uygulama). Nexus bu dosyaları **sürüm numarasıyla** saklar:

- Sunucuya kurulacak sürüm Nexus'tan alınır.
- "Geçen haftaki sürüme dön" denince eski jar Nexus'tadır → **rollback** buna dayanır (OPS-8).
- Derleme çıktısı **git'e konmaz** — git kaynak kod içindir.

## Repolar

| Repo | Tür | Ne işe yarar? |
|---|---|---|
| `maven-releases` | hosted | Kesin sürümler (`1.0.0`). **Bir kez yüklenir, asla değişmez.** |
| `maven-snapshots` | hosted | Geliştirme sürümleri (`4.0.0-SNAPSHOT`). Her build'de yenisi yüklenebilir. |
| `maven-central` | proxy | İnternetteki Maven Central'ın önbelleği — kütüphane bir kez iner, sonra buradan verilir. |
| `maven-public` | group | Hepsini tek adreste birleştirir. |

**SNAPSHOT vs RELEASE:** `-SNAPSHOT` "henüz bitmedi, geliştiriliyor" demek; her push'ta yenisi yüklenir. Release ise kalıcıdır: canlıdaki `4.0.0` ile depodaki `4.0.0` her zaman **aynı dosya** olmalı. Bu yüzden release'in üzerine yazılamaz.

## Kurulum

### 1. Başlatma

```powershell
docker compose stop sonarqube sonar-db   # RAM: Docker'ın toplamı ~7.6 GB, ikisi birden sığmıyor
docker compose up -d nexus
docker logs -f nexus                      # "Started SonatypeNexusRepositoryApplication" görünce Ctrl+C
```

İlk açılış logunda çok sayıda `INFO` ve `Running failed upgrade task ...` satırı görünür — bunlar ilk kurulum görevleri, sonları `RUNNING -> OK`. `WARN java.util.prefs - Could not lock User prefs` Docker'da bilinen, zararsız bir uyarı. Gerçek sorunları aramak için:

```powershell
docker logs nexus 2>&1 | Select-String "ERROR"
```

### 2. İlk giriş

```powershell
docker exec nexus cat /nexus-data/admin.password
```

http://localhost:8081 → Sign in → `admin` + bu şifre → sihirbaz:

- **Yeni şifre:** Jenkins ve SonarQube'den farklı.
- **Anonymous access:** ❌ kapalı — giriş yapmayan kimse depoyu göremez.

> Kullanıcı listesinde `anonymous` kullanıcısı "Active" görünür; bu normal. Kullanıcı her zaman vardır, önemli olan **anonim erişimin kapalı** olmasıdır. Doğrulama: giriş yapmadan `/repository/maven-public/` → **401**.

### 3. Rol: `ci-deployer` (en az yetki)

Settings → Security → Roles → Create Role → Nexus role

- Role ID: `ci-deployer`
- Privileges (8 adet):

```
nx-repository-view-maven2-maven-releases-add
nx-repository-view-maven2-maven-releases-browse
nx-repository-view-maven2-maven-releases-edit
nx-repository-view-maven2-maven-releases-read
nx-repository-view-maven2-maven-snapshots-add
nx-repository-view-maven2-maven-snapshots-browse
nx-repository-view-maven2-maven-snapshots-edit
nx-repository-view-maven2-maven-snapshots-read
```

**`-delete` yok.** Jenkins yükleyebilir ama silemez. Şifre çalınsa bile eski sürümler silinemez → rollback imkânı korunur.

> ⚠️ **`view` ile `admin` karıştırılmamalı (OPS-7'de yaşandı).**
> İsimleri neredeyse aynı ama bambaşka yetkiler:
>
> | Yetki | Neye izin verir? |
> |---|---|
> | `nx-repository-`**`view`**`-...-read` | Repo **içeriğini** okumak (dosya indirmek) — Maven'ın ihtiyacı bu |
> | `nx-repository-`**`admin`**`-...-read` | Repo **ayarlarını** görmek — CI'ın ihtiyacı yok |
>
> Rolde yanlışlıkla `admin-read` seçilmişti. curl testi (sadece PUT) geçti, ama Maven deploy'dan önce
> `maven-metadata.xml`'i **okuduğu** için `403` aldı. Kontrol: rolün **Effective Permissions** listesindeki
> 8 yetkinin hepsi `nx-repository-view-` ile başlamalı.

### 4. Kullanıcı: `jenkins-deployer`

Settings → Security → Users → Create Local User

- ID: `jenkins-deployer`, Status: Active
- Roles: **sadece** `ci-deployer` (`nx-admin` değil)

**İnsan hesabı ≠ makine hesabı.** `admin` bir insan hesabı, `jenkins-deployer` bir makine hesabı. Makineler insan hesabıyla bağlanmaz: biri işten ayrılınca pipeline'lar çökmemeli, makine şifresi değişince kimsenin girişi bozulmamalı.

### 5. Jenkins credential

Manage Jenkins → Credentials → Global → **Username with password**

- Username: `jenkins-deployer`
- ID: `nexus-deployer`

Pipeline'da kullanım:

```groovy
withCredentials([usernamePassword(credentialsId: 'nexus-deployer',
                                  usernameVariable: 'NX_USER',
                                  passwordVariable: 'NX_PASS')]) {
    sh '''curl -u "$NX_USER:$NX_PASS" ...'''   // tek tırnak: şifreyi Groovy değil shell açar
}
```

Şifre logda `****` olarak maskelenir (Credentials Binding plugin'i).

## Doğrulama (`agent-testi` #3)

| Deneme | HTTP kodu | Kanıtladığı kural |
|---|---|---|
| İlk yükleme (`maven-releases`) | **201** Created | Deploy kullanıcısı yükleyebiliyor |
| Aynı release'i tekrar yükleme | **409** Conflict | Release değişmez, üzerine yazılamaz |
| Silme | **403** Forbidden | Deploy kullanıcısı silemez (en az yetki) |

Not: Testte `curl` 4xx kodlarında bile build'i durdurmadı, çünkü sunucuya ulaştığı sürece çıkış kodu 0'dır. Gerçek pipeline'da `curl -f` kullanılır (4xx/5xx → hata → pipeline durur).

## Bakım notları

| Durum | Ne yapılır |
|---|---|
| Deploy **401** veriyor | Şifre yanlış ya da değişti → Jenkins'te `nexus-deployer` credential'ını güncelle |
| Deploy **403** veriyor | Kullanıcının o repoya yetkisi yok → `ci-deployer` rolündeki yetkilere bak |
| Deploy **409** veriyor | Aynı release sürümü zaten var → sürüm numarasını artır (release'ler değişmez) |
| Maven deploy'da 401, şifre doğru | `settings.xml`'deki `<server><id>` ile `pom.xml`'deki repository `<id>` uyuşmuyor (OPS-7) |

## Bilinen kalıntı

Test sırasında `maven-releases` içine `com/senaozlab/deneme/1.0.3/deneme-1.0.3.txt` yüklendi. Jenkins silemediği için (bilerek) duruyor; istenirse Nexus arayüzünden `admin` ile silinebilir.
