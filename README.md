# jenkins-java-ci-pipeline

Automated, reproducible, and secure CI platform for Java teams featuring Jenkins, SonarQube quality gates, and artifact management.

SenaOz DevOps Lab Java ekibi için CI platformu. Geliştiriciler kod push ettiğinde testler çalışır, kod kalitesi denetlenir, geçen sürümler artifact deposuna yüklenir.

## Mimari

```
git push ──► Jenkins ──► mvn test ──► SonarQube ──► Quality Gate
                                                     ├─ ❌ kalmadı → pipeline durur
                                                     └─ ✅ geçti  → .jar Nexus'a yüklenir
```

## Bileşenler

| Servis     | Adres                  | Görevi                          |
|------------|------------------------|---------------------------------|
| Jenkins    | http://localhost:8080  | Pipeline'ları çalıştırır        |
| SonarQube  | http://localhost:9000  | Kod kalitesi analizi            |
| Nexus      | http://localhost:8081  | Artifact (.jar) deposu          |

## Kurulum

_(OPS-2'de doldurulacak)_

## Katkı kuralları

- `main` branch'ine doğrudan push yapılmaz; her değişiklik bir **Pull Request** ile gelir.
- Her iş bir ticket'a (GitHub Issue) bağlıdır.
- Branch adı: `feature/OPS-<no>-<kisa-aciklama>` — örnek: `feature/OPS-2-compose-kurulumu`
- Commit mesajı: `OPS-<no>: <ne yapıldı>` — örnek: `OPS-2: jenkins servisini ekle`
- Şifre, token, anahtar **asla** repoya girmez (bkz. `.gitignore`).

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
