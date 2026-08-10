#!/bin/bash
# ============================================================
# SNS Auto ERP - VPS Deployment Script
# Run this INSIDE your VPS via SSH: bash deploy.sh
# ============================================================

set -e
echo "======================================================"
echo "  SNS Auto ERP - VPS Deployment Script"
echo "======================================================"

# ── Step 1: Update System ──────────────────────────────────
echo ""
echo "📦 [1/7] Updating system packages..."
apt update -y && apt upgrade -y

# ── Step 2: Install Node.js 20 ────────────────────────────
echo ""
echo "⬇️  [2/7] Installing Node.js 20 LTS..."
if ! command -v node &> /dev/null; then
  curl -fsSL https://deb.nodesource.com/setup_20.x | bash -
  apt install -y nodejs
else
  echo "  Node.js already installed: $(node -v)"
fi

# ── Step 3: Install PM2 & Nginx ───────────────────────────
echo ""
echo "⚙️  [3/7] Installing PM2 and Nginx..."
npm install -g pm2 2>/dev/null || true
apt install -y nginx

# ── Step 4: Clone / Update repo ───────────────────────────
echo ""
echo "📂 [4/7] Cloning/updating app from GitHub..."
if [ -d "/var/www/sns-billing" ]; then
  echo "  Repo already exists — pulling latest changes..."
  cd /var/www/sns-billing
  git pull origin main
else
  cd /var/www
  git clone https://github.com/rmukesh19/ssn.billing.git /var/www/sns-billing
  cd /var/www/sns-billing
fi

# ── Step 5: Create .env file ──────────────────────────────
echo ""
echo "🔐 [5/7] Setting up environment variables..."
if [ ! -f ".env" ]; then
  echo "  Creating .env file..."
  cat > .env << 'ENVEOF'
MONGODB_URI=mongodb+srv://mdharixtechsolutions_db_user:MFXlMhxuJObmwEbw@cluster0.umw9gkp.mongodb.net/sns-billing?retryWrites=true&w=majority&appName=Cluster0
PORT=3004
GEMINI_API_KEY=YOUR_GEMINI_API_KEY_HERE
APP_URL=https://snsauto.harixtechsolutions.com
ADMIN_SECRET_CODE=HarixTechAdmin2026
JWT_SECRET=sns_billing_jwt_secret_2026_secure
ENVEOF
  echo ""
  echo "  ⚠️  IMPORTANT: Edit .env and add your real GEMINI_API_KEY!"
  echo "  Run: nano /var/www/sns-billing/.env"
else
  echo "  .env already exists — skipping."
fi

# ── Step 6: Install deps & Build ──────────────────────────
echo ""
echo "🔨 [6/7] Installing dependencies and building..."
npm install
npm run build
echo "  ✅ Build complete!"

# ── Step 7: Start with PM2 ────────────────────────────────
echo ""
echo "🚀 [7/7] Starting app with PM2..."
pm2 stop sns-billing 2>/dev/null || true
pm2 delete sns-billing 2>/dev/null || true
NODE_ENV=production pm2 start dist/server.cjs --name "sns-billing"
pm2 save
pm2 startup | tail -1 | bash 2>/dev/null || true

# ── Configure Nginx ───────────────────────────────────────
echo ""
echo "🌐 Configuring Nginx reverse proxy..."
cat > /etc/nginx/sites-available/sns-billing << 'NGINXEOF'
server {
    listen 80;
    server_name snsauto.harixtechsolutions.com 360snsauto.harixtechsolutions.com ssn.billing.harixtechsolutions.com ssnbilling.harixtechsolutions.com;

    # Increase upload size for file uploads
    client_max_body_size 50M;

    location / {
        proxy_pass http://localhost:3004;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_cache_bypass $http_upgrade;
        proxy_read_timeout 300;
        proxy_connect_timeout 300;
    }
}
NGINXEOF

# Enable site
rm -f /etc/nginx/sites-enabled/default
ln -sf /etc/nginx/sites-available/sns-billing /etc/nginx/sites-enabled/sns-billing

# Test and reload nginx
nginx -t && systemctl restart nginx && systemctl enable nginx

# ── Done ──────────────────────────────────────────────────
echo ""
echo "======================================================"
echo "  ✅ DEPLOYMENT COMPLETE!"
echo "======================================================"
echo ""
echo "  🌍 App running at:  https://snsauto.harixtechsolutions.com"
echo "  🔑 Login:           admin / Admin@123"
echo ""
echo "  📋 Useful commands:"
echo "     pm2 status                → check app status"
echo "     pm2 logs sns-billing      → view app logs"
echo "     pm2 restart sns-billing   → restart app"
echo "     systemctl status nginx    → check nginx"
echo "======================================================"
