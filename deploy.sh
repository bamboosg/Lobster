#!/usr/bin/env bash
# Chạy trong Google Cloud Shell:  bash deploy.sh MA_DU_AN
# Chạy lại lệnh này để cập nhật; mã sửa và dữ liệu được giữ nguyên.
set -euo pipefail
cd "$(dirname "$0")"
PROJECT="${1:?Thiếu mã dự án. Ví dụ: bash deploy.sh ten-du-an-123}"
REGION="asia-southeast1"
SERVICE="chuoi-ngay"
SA="chuoi-ngay@${PROJECT}.iam.gserviceaccount.com"
G=(gcloud --project "$PROJECT" --quiet)

# Dự án mới cần vài phút để quyền có hiệu lực, nên thử lại khi lỗi
retry() { local i; for i in 1 2 3; do "$@" && return 0; [ "$i" = 3 ] || { echo "    Chưa được, thử lại sau 60 giây"; sleep 60; }; done; return 1; }

echo "1/5 Bật dịch vụ"
"${G[@]}" services enable run.googleapis.com cloudbuild.googleapis.com artifactregistry.googleapis.com firestore.googleapis.com iam.googleapis.com

echo "2/5 Chuẩn bị Firestore"
if TYPE=$("${G[@]}" firestore databases describe --database='(default)' --format='value(type)' 2>/dev/null); then
  if [ "$TYPE" != "FIRESTORE_NATIVE" ]; then
    echo "Dự án này đang dùng Datastore. Hãy tạo một dự án mới rồi chạy lại."; exit 1
  fi
  echo "    Dùng cơ sở dữ liệu có sẵn (collection: months)"
else
  retry "${G[@]}" firestore databases create --location="$REGION" --type=firestore-native
fi

echo "3/5 Cấp quyền"
"${G[@]}" iam service-accounts describe "$SA" >/dev/null 2>&1 || { "${G[@]}" iam service-accounts create chuoi-ngay --display-name="Trang chuoi ngay"; sleep 10; }
retry "${G[@]}" projects add-iam-policy-binding "$PROJECT" --member="serviceAccount:$SA" --role=roles/datastore.user --condition=None >/dev/null
NUM=$("${G[@]}" projects describe "$PROJECT" --format='value(projectNumber)')
retry "${G[@]}" projects add-iam-policy-binding "$PROJECT" --member="serviceAccount:${NUM}-compute@developer.gserviceaccount.com" --role=roles/run.builder --condition=None >/dev/null

if [ ! -s .edit-key ]; then (umask 077; openssl rand -hex 16 > .edit-key); fi
KEY=$(cat .edit-key)

echo "4/5 Đưa trang lên (vài phút)"
retry "${G[@]}" run deploy "$SERVICE" --source . --region "$REGION" --service-account "$SA" \
  --allow-unauthenticated --max-instances 2 --memory 256Mi --set-env-vars "EDIT_KEY=$KEY"
URL=$("${G[@]}" run services describe "$SERVICE" --region "$REGION" --format='value(status.url)')

echo "5/5 Kiểm tra"
if [ -f seed.json ]; then
  curl -fsS --retry 5 --retry-all-errors -X POST "$URL/api/days" -H "X-Edit-Key: $KEY" -H 'Content-Type: application/json' --data-binary @seed.json >/dev/null
  mv seed.json seed.done
  echo "    Đã chuyển ngày 27/12 sang trang mới"
fi
curl -fsS --retry 5 --retry-all-errors "$URL/api/months" >/dev/null

echo
echo "XONG"
echo "Link công khai (chỉ xem): $URL"
echo "Link sửa (giữ riêng):     $URL/#sua=$KEY"
