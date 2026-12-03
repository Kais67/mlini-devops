#!/bin/bash
URL="${1:-http://localhost:3500/health}"

echo "Smoke test sur $URL"
for i in 1 2 3 4 5; do
  if curl -f -s "$URL" > /dev/null; then
    echo "PASSED"
    exit 0
  fi
  echo "Tentative $i/5 echouee, nouvel essai dans 2s..."
  sleep 2
done

echo "FAILED"
exit 1