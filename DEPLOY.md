# دليل النشر على VPS بـ Docker

## ١) جهّز السيرفر

أي VPS بـ Ubuntu 22.04+ من Hetzner / Contabo / DigitalOcean (1 vCPU + 2GB RAM يكفي للبداية).

```bash
# دخول على السيرفر
ssh root@YOUR_SERVER_IP

# تحديث وتركيب Docker
apt update && apt upgrade -y
curl -fsSL https://get.docker.com | sh
apt install -y docker-compose-plugin git ufw

# Firewall
ufw allow OpenSSH
ufw allow 80/tcp
ufw allow 443/tcp
ufw --force enable

# مستخدم بدل root (اختياري لكن مفضّل)
adduser deploy
usermod -aG docker deploy
su - deploy
```

## ٢) ارفع الكود

```bash
# على جهازك المحلي
cd /Users/mohamed/Desktop/qodah
git init && git add . && git commit -m "initial"

# على GitHub: أنشئ repo private وارفع
git remote add origin git@github.com:USER/qodah.git
git push -u origin main

# على السيرفر
cd /home/deploy
git clone git@github.com:USER/qodah.git
cd qodah
```

أو بدون git:
```bash
# على جهازك
rsync -avz --exclude node_modules --exclude .env /Users/mohamed/Desktop/qodah/ deploy@SERVER:/home/deploy/qodah/
```

## ٣) جهّز الـ env

```bash
cd ~/qodah
cp .env.example .env

# ولّد secrets قوية
echo "POSTGRES_PASSWORD=$(openssl rand -base64 32)" 
echo "JWT_ACCESS_SECRET=$(openssl rand -hex 48)"
echo "JWT_REFRESH_SECRET=$(openssl rand -hex 48)"
echo "ENCRYPTION_KEY=$(openssl rand -hex 32)"

nano .env
# الصق الـ secrets وحدد CORS_ORIGIN و DOMAIN
```

## ٤) شغّل الستاك

```bash
docker compose up -d --build

# تشييك:
docker compose ps
docker compose logs -f backend
curl http://localhost/health
```

## ٥) ربط الدومين

في DNS الدومين (Cloudflare/Namecheap):
- نوع `A` → اسم `api` → القيمة IP السيرفر

استنى 5-10 دقايق وتأكد:
```bash
dig api.yourdomain.com
```

## ٦) فعّل HTTPS بـ Let's Encrypt

```bash
# تأكد إن nginx شغال على :80 (هو شغال من الستاك)
# اطلب الشهادة (مرة واحدة)
docker compose run --rm certbot certonly \
  --webroot -w /var/www/certbot \
  -d api.yourdomain.com \
  --email you@yourdomain.com \
  --agree-tos --no-eff-email

# فعّل الـ HTTPS config
mv nginx/conf.d/qodah-http.conf nginx/conf.d/qodah-http.conf.disabled
mv nginx/conf.d/qodah-https.conf.disabled nginx/conf.d/qodah-https.conf

# عدّل الدومين في الفايل
sed -i 's/api.example.com/api.yourdomain.com/g' nginx/conf.d/qodah-https.conf

# أعد تشغيل nginx
docker compose restart nginx

# تأكد:
curl -I https://api.yourdomain.com/health
```

التجديد التلقائي شغّال (كل 12 ساعة بيشيك من container `certbot`).

## ٧) أنشئ الأدمن الأول

```bash
docker compose exec backend npm run seed
# admin@qodah.local / Admin@12345
```

**غير الباسورد فورًا** من الأبلكيشن أو من DB.

## ٨) عدّل الموبايل

في `mobile/lib/core/constants/api_constants.dart` غيّر الـ default أو اعمل build بـ:
```bash
flutter build ipa --dart-define=API_BASE_URL=https://api.yourdomain.com
flutter build apk --release --dart-define=API_BASE_URL=https://api.yourdomain.com
```

## أوامر يومية

```bash
docker compose ps                    # حالة الكونتينرز
docker compose logs -f backend       # لوجز الباك إند
docker compose logs -f nginx
docker compose restart backend       # إعادة تشغيل
docker compose down                  # إيقاف الستاك
docker compose up -d --build         # تحديث بعد تغيير الكود
docker compose exec db psql -U qodah # دخول الـ DB
```

## النسخ الاحتياطي (Backup)

```bash
# كل يوم في cron:
docker compose exec -T db pg_dump -U qodah qodah | gzip > /home/deploy/backups/qodah-$(date +%F).sql.gz

# الصور:
docker run --rm -v qodah_qodah_uploads:/data -v $(pwd):/backup alpine \
  tar czf /backup/uploads-$(date +%F).tar.gz -C /data .
```

اعمل cron job:
```bash
crontab -e
# يوميًا الساعة 3 صباحًا:
0 3 * * * cd /home/deploy/qodah && docker compose exec -T db pg_dump -U qodah qodah | gzip > /home/deploy/backups/qodah-$(date +\%F).sql.gz
```

## التحديثات

```bash
cd ~/qodah
git pull
docker compose up -d --build backend
# الـ migrations بتشتغل تلقائيًا (prisma migrate deploy في الـ entrypoint)
```

## لو حصلت مشكلة

```bash
docker compose logs backend --tail=200
docker compose exec backend sh    # دخول الكونتينر
docker compose exec db psql -U qodah qodah  # دخول DB

# Restart كل حاجة:
docker compose down
docker compose up -d
```
