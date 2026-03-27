#!/usr/bin/env bash
set -euo pipefail

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

info()  { echo -e "${GREEN}[OK]${NC} $1"; }
warn()  { echo -e "${YELLOW}[WARN]${NC} $1"; }
fail()  { echo -e "${RED}[FAIL]${NC} $1"; exit 1; }

echo "=== Cube Core Validation ==="
echo ""

# 1. Check Docker is running
if ! docker info > /dev/null 2>&1; then
  fail "Docker is not running. Please start Docker Desktop first."
fi
info "Docker is running"

# 2. Check .env file exists and is not empty
if [ ! -f .env ]; then
  fail ".env file not found. Copy .env.example to .env and fill in your values."
fi
if [ ! -s .env ]; then
  fail ".env file is empty. Fill in your Trino connection details."
fi
# Check for unfilled placeholders
if grep -q '<TRINO_HOST>\|<TRINO_USER>\|<RANDOM_SECRET>\|<CATALOG>' .env; then
  warn ".env still contains placeholder values. Fill in your actual Trino details before connecting."
fi
info ".env file exists and is not empty"

# 3. Start Cube Core
echo ""
echo "Starting Cube Core..."
docker compose up -d

# 4. Wait for Cube to be healthy
echo ""
echo "Waiting for Cube to be ready..."
TIMEOUT=60
INTERVAL=5
ELAPSED=0

while [ $ELAPSED -lt $TIMEOUT ]; do
  HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:4000/readyz 2>/dev/null || echo "000")
  if [ "$HTTP_CODE" = "200" ]; then
    info "Cube is healthy (localhost:4000)"
    break
  fi
  echo "  ...waiting (${ELAPSED}s / ${TIMEOUT}s)"
  sleep $INTERVAL
  ELAPSED=$((ELAPSED + INTERVAL))
done

if [ $ELAPSED -ge $TIMEOUT ]; then
  echo ""
  fail "Cube did not become healthy within ${TIMEOUT}s. Dumping logs:"
  docker compose logs cube --tail 50
  exit 1
fi

# 5. Hit Cube meta API to confirm Trino connection
echo ""
echo "Checking Cube meta API..."
API_SECRET=$(grep CUBEJS_API_SECRET .env | cut -d= -f2)
META_RESPONSE=$(curl -s -w "\n%{http_code}" \
  -H "Authorization: ${API_SECRET}" \
  http://localhost:4000/cubejs-api/v1/meta 2>/dev/null)

HTTP_CODE=$(echo "$META_RESPONSE" | tail -1)
BODY=$(echo "$META_RESPONSE" | head -n -1)

if [ "$HTTP_CODE" = "200" ]; then
  CUBE_COUNT=$(echo "$BODY" | python3 -c "import sys,json; print(len(json.load(sys.stdin).get('cubes',[])))" 2>/dev/null || echo "?")
  info "Cube meta API responded — ${CUBE_COUNT} cube(s) loaded"
else
  warn "Meta API returned HTTP ${HTTP_CODE}. Cube may still be initializing or Trino connection may have failed."
  echo "  Response: $(echo "$BODY" | head -c 200)"
  echo ""
  echo "  Docker logs (last 30 lines):"
  docker compose logs cube --tail 30
fi

# 6. Print success summary
echo ""
echo "==========================================="
echo -e "${GREEN}Cube Core is running!${NC}"
echo "==========================================="
echo ""
echo "  Playground UI:  http://localhost:4000"
echo "  SQL API:        localhost:15432"
echo "  REST API:       http://localhost:4000/cubejs-api/v1"
echo ""
echo "  Sample REST query:"
echo '  curl http://localhost:4000/cubejs-api/v1/load \'
echo "    -H \"Authorization: ${API_SECRET}\" \\"
echo '    -H "Content-Type: application/json" \'
echo '    -d '"'"'{"query":{"measures":["orders.total_orders"],"timeDimensions":[{"dimension":"orders.order_date","granularity":"month"}]}}'"'"
echo ""
