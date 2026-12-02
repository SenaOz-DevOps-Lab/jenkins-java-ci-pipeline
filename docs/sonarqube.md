# SonarQube Entegrasyonu ve Quality Gate (OPS-5)

Bu belge, SonarQube'ü Jenkins'e nasıl bağladığımızı ve **neden böyle yaptığımızı** anlatıyor.

## SonarQube ne işe yarıyor?

Kodu okuyup bug riski olan, tekrar eden, güvenlik açığı içeren ve test edilmemiş kısımları bulur. **Quality Gate** kurallarına göre "geçti / kaldı" kararı verir. Jenkins bu karara bakarak pipeline'ı devam ettirir ya da durdurur.

## İletişim: iki yönlü

```
           ① "Şu kodu analiz et"  (token ile)
  Jenkins ─────────────────────────────────► SonarQube
  (agent)                                        │
     ▲                                           │ analiz eder
     │   ② "Analiz bitti: GEÇTİ / KALDI"         │
     └───────────────────────────────────────────┘
                   (webhook)
```

- **① Token:** Jenkins, SonarQube'e "ben yetkiliyim" demek için token kullanır.
- **② Webhook:** Analiz zaman alır. Jenkins "bitti mi?" diye sürekli sormaz; SonarQube bitince kendisi haber verir. Webhook yoksa pipeline Quality Gate sonucunu **sonsuza kadar bekler**.

## Kurulum adımları

### 1. SonarQube'ü başlat ve ilk giriş

```powershell
docker compose up -d sonarqube      # sonar-db'yi önce kendisi başlatır (healthcheck)
docker logs -f sonarqube            # "SonarQube is operational" görünce Ctrl+C
```

http://localhost:9000 → `admin` / `admin` → SonarQube hemen yeni şifre ister. Bu şifre Jenkins şifresiyle **aynı olmamalı** (biri sızarsa diğeri güvende kalsın).

### 2. Token üret

**My Account → Security → Generate Tokens**

| Alan | Değer | Neden |
|---|---|---|
| Name | `jenkins` | Token'ı kimin kullandığı belli olsun; sızarsa hangisini iptal edeceğimizi biliriz |
| Type | Global Analysis Token | Sadece analiz yapabilir, yönetici işlemi yapamaz (en az yetki) |
| Expires in | 90 days | Süresiz token sızarsa sonsuza kadar geçerli kalır |

Token yalnızca bir kez gösterilir. Hiçbir dosyaya, sohbete, repoya yazılmaz.

### 3. Jenkins tarafı

- **Plugin:** SonarQube Scanner (ihtiyaç anında kuruldu — OPS-3'teki kural)
- **Credential:** Manage Jenkins → Credentials → Global → **Secret text**, ID: `sonar-token`
  - Pipeline token'ı hiç görmez, sadece ID ile ister. Token yenilenince Jenkinsfile değişmez.
- **Sunucu:** Manage Jenkins → System → SonarQube servers
  - Name: `sonarqube`
  - Server URL: `http://sonarqube:9000`
  - Token: `sonar-token`

### 4. Webhook

SonarQube → Administration → Configuration → Webhooks → Create

- Name: `jenkins`
- URL: `http://jenkins:8080/sonarqube-webhook/` (sondaki `/` dahil)

### 5. Quality Gate

Varsayılan **Sonar way** kullanılıyor. Kuralları **yeni kod** için geçerli ("Clean as You Code"): eski kodun hepsini bir anda düzeltmek imkânsızdır, ama yeni eklenen kod temiz olmak zorundadır.

## 🚨 En önemli tuzak: `localhost` değil, servis adı

Container'ın içinde `localhost` = **o container'ın kendisi**.

```
Tarayıcı ── localhost:9000 ──► SonarQube ✅   (port bilgisayara açık)
agent-1  ── localhost:9000 ──► agent-1'in kendisi ❌
agent-1  ── sonarqube:9000 ──► SonarQube ✅   (ci-net iç DNS'i)
```

Test edildi (`agent-testi` #2): `sonarqube:9000` → `"status":"UP"`, `localhost:9000` → `exit code 7` (curl: bağlanamadı).

## ⚠️ Risk kabulü: local webhook validation kapatıldı

SonarQube, webhook'ların iç ağ adreslerine gönderilmesini varsayılan olarak engelliyor. Sebep: **SSRF** (Server-Side Request Forgery) — kötü niyetli biri SonarQube'ü aracı yapıp iç ağdaki sistemlere istek attırabilir.

Bizde Jenkins ile SonarQube aynı Docker iç ağında (`ci-net`), bu yüzden webhook reddedildi:

> *Invalid URL: loopback, wildcard, link-local, site-local ... addresses are not allowed for webhooks.*

**Karar:** Administration → General Settings → Security → **Enable local webhooks validation: kapalı**.

**Gerekçe:** Jenkins ve SonarQube dışarıya kapalı (portlar `127.0.0.1`'e bağlı); iç ağdaki sistemlere başkasının erişimi yok. **Jenkins veya SonarQube ağa açılırsa bu karar yeniden değerlendirilmeli.**

## Bakım notları

| Durum | Ne yapılır |
|---|---|
| Sonar adımı **401** veriyor | Token'ın süresi (90 gün) dolmuş olabilir → yeni token üret, Jenkins'te `sonar-token` credential'ını güncelle |
| Pipeline Quality Gate adımında **bekliyor** | Webhook yok ya da URL yanlış → SonarQube Webhooks sayfasında son teslimat durumuna bak |
| SonarQube açılmıyor | `docker logs sonarqube` — sebep genelde logda yazar (RAM, veritabanı bağlantısı) |

## Teknik borç

- Webhook **secret (HMAC imzası)** eklenmedi — iç ağda sahte webhook riski yok. Jenkins ağa açılırsa eklenmeli.
- Gerçek kod analizi ve Quality Gate'in pipeline'ı durdurması **OPS-7**'de petclinic ile test edilecek.
