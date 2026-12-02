# CI Pipeline: spring-petclinic (OPS-7)

Bu belge, platformun ilk gerçek "müşterisi" olan **spring-petclinic** uygulamasının pipeline'ını anlatıyor: nerede durduğu, ne yaptığı ve kurulurken yaşanan hatalar.

## Repolar

| Repo | Sahibi | İçinde ne var? |
|---|---|---|
| [jenkins-java-ci-pipeline](https://github.com/SenaOz-DevOps-Lab/jenkins-java-ci-pipeline) | DevOps ekibi | Platform: compose, belgeler |
| [spring-petclinic](https://github.com/SenaOz-DevOps-Lab/spring-petclinic) (fork) | Geliştirici ekibi | Uygulama + `Jenkinsfile` + `ci/settings.xml` |

Pipeline **uygulama repo'sunda** yaşar (**Pipeline as Code**): kodla birlikte versiyonlanır, PR ile değişir, review edilir.

## Akış

```
git push ──► Jenkins (2 dk'da bir repo'yu tarar)
                │
                ▼
① Build & Test     ./mvnw -B clean verify          derle, 81 test, checkstyle, JaCoCo
② SonarQube        withSonarQubeEnv('sonarqube')   analiz (token kasadan)
③ Quality Gate     waitForQualityGate              KALDIysa pipeline DURUR
④ Nexus'a Yükle    when { branch 'main' }          jar → maven-snapshots
```

- **Feature branch'ler** ①–③'ü çalıştırır, ④ atlanır: review edilmemiş kod depoya girmez.
- **main** dört stage'in hepsini çalıştırır.

## Jenkins tarafı: Multibranch Pipeline

New Item → **Multibranch Pipeline** (⚠️ sıradan "Pipeline" değil) → `spring-petclinic`

| Ayar | Değer | Neden |
|---|---|---|
| Branch source | **Git** (GitHub değil) | GitHub kaynağı API kullanır; girişsiz saatte 60 istek limiti var |
| Repository | `https://github.com/SenaOz-DevOps-Lab/spring-petclinic.git` | Public, credential gerekmez |
| Script Path | `Jenkinsfile` | |
| Scan trigger | Periodically, **2 minutes** | Jenkins `localhost`'ta; GitHub webhook'u ona ulaşamaz → polling |

Doğru türü seçtiğinin işareti: ayar sayfasında **"Branch Sources"** başlığı olur, "Pipeline script" kutusu olmaz.

## Uygulama repo'sundaki dosyalar

| Dosya | Görevi |
|---|---|
| `Jenkinsfile` | 4 stage + `options` (timestamps, 30 dk timeout, son 10 build, eşzamanlı build yok) |
| `pom.xml` → `<distributionManagement>` | `mvn deploy` jar'ı nereye yükleyecek: `nexus-releases` / `nexus-snapshots` |
| `ci/settings.xml` | Nexus kimliği `${env.NX_USER}` / `${env.NX_PASS}`'tan okunur — **dosyada şifre yok** |

`pom.xml`'deki `<id>` ile `ci/settings.xml`'deki `<server><id>` **aynı olmalı**; Maven şifreyi bu id üzerinden eşleştirir (uyuşmazsa 401).

## Sonuç

- 81 test (4'ü Docker olmadığı için bilerek atlanıyor — MySQL/Postgres testleri `disabledWithoutDocker`)
- Quality Gate: **OK** (webhook ile ~3 sn)
- main build #2 → `spring-petclinic-4.0.0-<zaman damgası>-1.jar` Nexus `maven-snapshots`'ta
  - SNAPSHOT yüklemelerinde Maven `SNAPSHOT` yerine zaman damgası + sıra no yazar; en yenisi `maven-metadata.xml`'de tutulur
  - Yanında `.md5` / `.sha1` (bütünlük kontrolü) ve `cyclonedx.json` (**SBOM** — jar'daki tüm kütüphanelerin listesi) yüklenir

## Kurulumda yaşanan hatalar

| # | Belirti | Sebep | Çözüm |
|---|---|---|---|
| 1 | Job'da "Branch Sources" yok | "Pipeline" türü seçilmiş, "Multibranch Pipeline" değil | Job silinip doğru türle yeniden açıldı |
| 2 | `mkdir: cannot create directory '/home/jenkins/.m2/wrapper': Permission denied` | `agent_1_m2` volume'u image'da olmayan bir klasöre bağlandığı için Docker onu **root** sahipliğinde oluşturdu; agent `jenkins` (uid 1000) kullanıcısıyla çalışıyor | `docker compose exec -u root agent-1 chown -R jenkins:jenkins /home/jenkins/.m2` — sahiplik volume'da kalıcı, ama volume sıfırdan oluşursa tekrar gerekir |
| 3 | `NoHttp: http:// URLs are not allowed` | Petclinic'in nohttp kuralı tüm dosyaları tarıyor; `ci/settings.xml`'deki XML şema (`xmlns`) adresleri `http://` | Şema satırları kaldırıldı. **Push'tan önce yerelde `mvn validate` ile yakalandı** (shift left) |
| 4 | main'de `HTTP Status: 403` (`maven-metadata.xml`) | `ci-deployer` rolünde `view-read` yerine `admin-read` seçilmişti | Rol düzeltildi — bkz. [nexus.md](nexus.md) |
| 5 | Merge sonrası main build'i birkaç dk gelmedi | Polling: son tarama merge'den 1 dk önceydi | Bekle ya da "Scan Multibranch Pipeline Now" |

### Hata ayıklamada işe yarayanlar

- **Logda `ERROR` kelimesi = sorun değil.** Testcontainers'ın "Docker bulunamadı" ve petclinic'in bilerek hata fırlatan `CrashController` testi `ERROR` basar ama build yeşildir. Sonucu belirleyen: çıkış kodu ve son satır (`Finished: SUCCESS`).
- **Nexus istek logu:** kim, neyi, hangi sonuçla istedi?
  ```powershell
  docker exec nexus sh -c "grep maven-snapshots /nexus-data/log/request.log | tail"
  ```
  `401` = kimlik yok/yanlış (authentication), `403` = kimlik doğru ama yetki yok (authorization).

## Teknik borç

- GitHub → Jenkins webhook yok (polling, ~2 dk gecikme)
- GitHub'da "Jenkins yeşil değilse merge edilemez" kuralı (status check) yok — Jenkins dışarıdan erişilemiyor
- `.m2` sahiplik düzeltmesi compose'da otomatik değil (runbook'a — OPS-9)
