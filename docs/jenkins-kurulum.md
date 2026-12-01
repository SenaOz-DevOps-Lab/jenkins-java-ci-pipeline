# Jenkins İlk Kurulum ve Güvenlik (OPS-3)

Bu belge, Jenkins'i ilk kez açarken **neyi neden yaptığımızı** anlatıyor. Jenkins'i sıfırdan kuran biri bu adımları izleyerek aynı sonuca ulaşmalı.

> Jenkins şirketin en değerli anahtarlarını saklar (GitHub token'ları, Nexus şifreleri, SSH anahtarları). Jenkins'i ele geçiren, şirketin geri kalanına da ulaşır. O yüzden güvenlik ayarları "sonra yaparız" denecek bir şey değil.

## 1. Kilidi açma

Jenkins ilk açılışta tek kullanımlık bir şifre üretir. Logda arayacağımıza doğrudan dosyadan okuyoruz:

```powershell
docker exec jenkins cat /var/jenkins_home/secrets/initialAdminPassword
```

`docker exec` çalışan bir container'ın **içinde** komut çalıştırır. Bu şifre kendi admin kullanıcımızı oluşturduktan sonra geçersiz olur.

## 2. Plugin seçimi: "Suggested" değil, "Select"

**"Install suggested plugins" kullanmadık.** O seçenek 20'den fazla plugin kuruyor ve çoğuna ihtiyacımız yok. Her plugin:

- bir **güvenlik açığı** riski taşır (Jenkins güvenlik uyarılarının çoğu plugin'lerden çıkar),
- bir **güncelleme yükü** getirir (uyumsuzluk hataları buradan çıkar),
- **RAM** tüketir.

Kural: **ihtiyacımız olanı kurarız, fazlasını kurmayız.** "Select plugins to install" → **None** → sadece şunlar:

| Plugin | Neden kurduk? |
|---|---|
| Folders | Job'ları klasörlere ayırmak (her ekibin kendi klasörü) |
| Pipeline | `Jenkinsfile` çalıştırabilmek — projenin kalbi |
| Pipeline Graph View | Stage'leri görsel olarak göstermek (Test ✅ → Sonar ✅ → Nexus ❌) |
| Git | Kodu GitHub'dan çekmek |
| GitHub Branch Source | Multibranch Pipeline: her branch ve PR için otomatik pipeline (OPS-7) |
| Credentials Binding | Şifreleri koda yazmadan pipeline'da kullanmak |
| Matrix Authorization Strategy | Kimin neyi yapabileceğini ayarlamak |
| Timestamper | Log satırlarına saat eklemek ("hangi adım uzun sürdü?") |
| Workspace Cleanup | Build sonrası çalışma klasörünü temizlemek (disk dolmasın, eski dosya karışmasın) |

Bu 9 plugin seçildi ama Jenkins'te ~80 plugin görünüyor. Geri kalanlar **bağımlılık** — seçtiklerimizin çalışması için otomatik geldiler (örneğin "Pipeline" aslında 20+ küçük plugin'den oluşan bir paket).

**Bilerek şimdi kurmadıklarımız:** SonarQube Scanner (OPS-5), Nexus (OPS-6), Docker (gerekirse sonra). Her plugin ihtiyaç duyulduğu ticket'ta kurulur — böylece neyin ne zaman, neden geldiği belli olur.

## 3. Admin kullanıcısı

- Kullanıcı adı olarak **`admin` kullanmadık**, kişisel kullanıcı adı kullandık.
  - Saldırganların ilk denediği kullanıcı adı `admin` — bu adı kullanmak şifre kırmanın yarısını onlara vermek demek.
  - Loglarda "bu işi kim yaptı?" sorusunun cevabı bir **kişi** olmalı, bir rol değil.
- Güçlü şifre kullanıldı. Şifre bu repoda **yok**.

## 4. Güvenlik ayarları

**Manage Jenkins → Security**

### Kimlik doğrulama (Authentication) — "Sen kimsin?"

- **Security Realm:** Jenkins' own user database
- **Allow users to sign up:** ❌ kapalı — açık olsaydı Jenkins'e ulaşabilen herkes kendine hesap açabilirdi.

### Yetkilendirme (Authorization) — "Neye iznin var?"

**Matrix-based security** seçildi:

| Kim | Yetki | Neden |
|---|---|---|
| Kişisel admin kullanıcısı | Overall → **Administer** | Platformu yöneten kişi. Administer diğer tüm yetkileri kapsar ("implied") |
| Authenticated Users | Overall → **Read** | Giriş yapan herkes görebilir ama değiştiremez |
| Anonymous | **Hiçbir şey** | Giriş yapmamış kimse hiçbir şey göremez |

Arkasındaki fikir: **en az yetki ilkesi** — herkese işini yapacak kadar yetki, fazlası değil.

> 🚨 **Kendini dışarıda bırakma!** Matrix'e geçerken Save'e basmadan **önce** kendi kullanıcını ekleyip Administer ver. Yoksa kendi Jenkins'ine giremezsin.

## 5. Doğrulama

| Test | Beklenen | Sonuç |
|---|---|---|
| Gizli pencerede http://localhost:8080 | Giriş ekranı, başka bir şey görünmez | ✅ |
| Giriş ekranında "Create an account" linki | Yok | ✅ |
| Giriş yapmadan API'ye istek (`/api/json`) | 403 Forbidden | ✅ |
| Kişisel kullanıcıyla giriş | Her şey görünür | ✅ |

## Sonraki adım

Bu ayarları şimdilik elle yaptık. Olgun ekipler bunları da kod olarak tutar (**JCasC — Jenkins Configuration as Code**, YAML dosyası). Önce elle yapıp ne olduğunu öğrendik; ileride koda dökülebilir.
