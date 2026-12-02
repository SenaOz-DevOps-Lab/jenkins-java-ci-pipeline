#!/bin/sh
# =========================================================
# petclinic "uygulama sunucusu" başlatıcısı — OPS-8
#
# /app/current.jar'ı çalıştırır. Jenkins yeni sürüm deploy edince
# /app/restart dosyasının içeriğini değiştirir; bu script bunu
# fark edip uygulamayı yeni jar ile yeniden başlatır.
# Agent'a Docker yetkisi vermeden deploy yapabilmenin yolu bu.
# =========================================================

cd /app
mkdir -p releases

# Volume ilk oluştuğunda root'a ait olur; agent (uid 1000) yazabilsin.
# (OPS-7'deki .m2 izin hatasının bu sefer önceden önlenmiş hali)
chown -R 1000:1000 /app

while true; do
  if [ -e current.jar ]; then
    echo "[run.sh] Baslatiliyor: $(readlink current.jar)"
    java -Xmx384m -jar current.jar --server.port=8080 &
    PID=$!
    STAMP=$(cat restart 2>/dev/null)

    # Uygulama çalıştığı sürece restart dosyasını izle
    while kill -0 "$PID" 2>/dev/null; do
      sleep 2
      if [ "$(cat restart 2>/dev/null)" != "$STAMP" ]; then
        echo "[run.sh] Yeni surum isareti geldi, yeniden baslatiliyor"
        kill "$PID"
        wait "$PID" 2>/dev/null
        break
      fi
    done
  else
    # Henüz hiç deploy yapılmadı
    sleep 3
  fi
done
