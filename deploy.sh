#!/usr/bin/env bash
# 루트 사용자 사이트 배포 — bling9540-spec/bling9540-spec.github.io
# 이 저장소는 https://bling9540-spec.github.io/ (호스트 루트)로 서빙된다.
# 목적: 루트 robots.txt + 루트 sitemap.xml 제공 → 3번 사이트(/planbnb-global/) 사이트맵 '가져올 수 없음' 해결.
# 3번 사이트 본체는 별도 저장소 bling9540-spec/planbnb-global 이며 여기서 건드리지 않는다.
# 사용: bash /workspace/bling9540-spec-root/deploy.sh
set -uo pipefail
REPO=bling9540-spec/bling9540-spec.github.io
BASE=https://bling9540-spec.github.io
cd "$(dirname "$0")"

echo "== 1) 저장소 확인 =="
if ! gh repo view "$REPO" --json name,visibility,defaultBranchRef --jq '.' 2>&1; then
  echo "!! 저장소 $REPO 가 없습니다. github.com/new 에서 이름 $REPO, Public, README 없이 생성한 뒤 다시 실행하세요." >&2
  exit 2
fi

echo "== 2) 커밋·푸시 =="
[ -d .git ] || git init -q
git symbolic-ref HEAD refs/heads/main 2>/dev/null || true
git remote get-url origin >/dev/null 2>&1 || git remote add origin "https://github.com/$REPO.git"
git remote set-url origin "https://github.com/$REPO.git"
git add -A
if git diff --cached --quiet 2>/dev/null && git rev-parse --verify HEAD >/dev/null 2>&1; then
  echo "  변경 없음 — 커밋 생략"
else
  git -c user.name="bling9540-spec" -c user.email="bling9540@naver.com" \
      commit -q -m "Root Pages site: robots.txt + sitemap index for /planbnb-global/" || true
fi
git branch -M main
git push -u origin main 2>&1 | tail -3

echo "== 3) Pages 상태 =="
gh api "/repos/$REPO/pages" --jq '{status,html_url,build_type,source}' 2>&1 | head -5 || true

echo "== 4) Pages 활성화 시도 (이미 켜져 있으면 무해) =="
gh api -X POST "/repos/$REPO/pages" -f 'source[branch]=main' -f 'source[path]=/' 2>&1 | head -5 || true

echo "== 5) 빌드 대기·라이브 확인 =="
for i in $(seq 1 18); do
  code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/robots.txt" || echo ERR)
  echo "  try $i: root robots.txt = $code"
  [ "$code" = "200" ] && break
  sleep 10
done
echo "-- 루트 --"
for u in "$BASE/" "$BASE/robots.txt" "$BASE/sitemap.xml" "$BASE/google6027a38653478b7c.html"; do
  echo "  $(curl -s -o /dev/null -w '%{http_code}' "$u")  $u"
done
echo "-- 기존 3번 사이트 영향 확인 --"
for u in "$BASE/planbnb-global/" "$BASE/planbnb-global/sitemap.xml" "$BASE/planbnb-global/robots.txt" "$BASE/planbnb-global/ko/"; do
  echo "  $(curl -s -o /dev/null -w '%{http_code}' "$u")  $u"
done
echo "-- 내용 --"
echo "robots.txt:"; curl -s "$BASE/robots.txt" | sed 's/^/    /'
echo "sitemap.xml:"; curl -s "$BASE/sitemap.xml" | sed 's/^/    /'
