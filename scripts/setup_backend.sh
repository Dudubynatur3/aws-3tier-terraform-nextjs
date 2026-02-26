#!/bin/bash
set -e
# Wait for base setup
while [ ! -f /tmp/setup_status.txt ]; do sleep 10; done
cd /home/ubuntu
# Remove if exists
rm -rf book-review-app
git clone https://github.com/pravinmishraaws/book-review-app.git
cd book-review-app/backend
npm install

# Inject /health route into src/server.js
sed -i 's/app.get("\/", (req, res) => {/app.get("\/health", (req, res) => res.status(200).send("OK"));\n    app.get("\/", (req, res) => {/' src/server.js

cat > .env << 'ENOV'
PORT=3001
DB_HOST=gemini-mysql-primary.cfeiq42w4jb6.eu-north-1.rds.amazonaws.com
DB_USER=admin
DB_PASS=GeminiDB.2024.P
DB_NAME=book_review_db
DB_DIALECT=mysql
JWT_SECRET=gemini-jwt-secret-2024
ALLOWED_ORIGINS=http://gemini-public-alb-1228783658.eu-north-1.elb.amazonaws.com
ENOV

# Test and Create DB
mysql -h gemini-mysql-primary.cfeiq42w4jb6.eu-north-1.rds.amazonaws.com -u admin -pGeminiDB.2024.P -e 'CREATE DATABASE IF NOT EXISTS book_review_db;'

# Start App
pm2 delete all || true
pm2 start src/server.js --name 'book-review-backend'
pm2 save

# Wait for startup
sleep 15
# Verify
curl -I http://localhost:3001/health
